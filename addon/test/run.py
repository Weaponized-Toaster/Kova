"""Test the keyboard in the real game, on a copy of the beepboop world. Opens a Minecraft window briefly."""
import json, os, shutil, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "addon"))
from build import JAR, MODRINTH, MODS, compile_jar

# The world was last saved with this mod, and will not open by itself without it.
TOM = ROOT / "toms-peripherals/build/toms_peripherals_fabric-26.3-1.3.1-kova.jar"

# "python run.py control" starts the game without the addon, to tell its crashes from the game's own.
NAME = sys.argv[1] if len(sys.argv) > 1 else "mc"
CONTROL = NAME.startswith("control")
VERSION = "26.3-0.20.1"
LOGGER = '''
local f = fs.open("/events.txt", "w")
parallel.waitForAny(function() shell.run("/kova/main.lua") end, function()
  while true do
    local ev = { os.pullEventRaw() }
    if ev[1]:find("^keyboard") then f.writeLine(textutils.serialise(ev, { compact = true })) f.flush() end
  end
end)
'''


def launch(name, jars, startup, timeout=90, files={}):
    """Run the game on a copy of the world with these mods. Returns its log and computer 0's folder."""
    game = ROOT / ".emu" / name
    shutil.rmtree(game, ignore_errors=True)
    (game / "mods").mkdir(parents=True)
    for jar in [*MODS.glob("cc-tweaked-*.jar"), *MODS.glob("fabric-api-*.jar"), *jars]:
        shutil.copy(jar, game / "mods")
    world = game / "saves/test"
    shutil.copytree(MODS.parent / "saves/beepboop", world, ignore=shutil.ignore_patterns("session.lock"))
    computer = world / "computercraft/computer/0"
    shutil.rmtree(computer)
    shutil.copytree(ROOT / "src", computer)
    (computer / "startup.lua").write_text(startup)
    for file, data in files.items():
        (computer / file).parent.mkdir(parents=True, exist_ok=True)
        (computer / file).write_bytes(data)
    (game / "options.txt").write_text("soundCategory_master:0.0\npauseOnLostFocus:false\nonboardAccessibility:false\n"
                                      "tutorialStep:none\nskipMultiplayerWarning:true\nmaxFps:60\nrenderDistance:6\nguiScale:2\n")

    meta = json.loads((MODRINTH / f"meta/versions/{VERSION}/{VERSION}.json").read_text())
    cp = [MODRINTH / f"meta/versions/{VERSION}/{VERSION}.jar"]
    for lib in meta["libraries"]:
        artifact = (lib.get("downloads") or {}).get("artifact")
        if artifact and artifact.get("path"):
            path = MODRINTH / "meta/libraries" / artifact["path"]
        else:
            group, name, version = lib["name"].split(":")[:3]
            path = MODRINTH / "meta/libraries" / group.replace(".", "/") / name / version / f"{name}-{version}.jar"
        if path.exists() and lib.get("include_in_classpath", True) and path not in cp:
            cp.append(path)
    natives = game / "natives"
    args = ["java", "-Xmx3G", "-XX:StackShadowPages=32", "--enable-native-access=ALL-UNNAMED", "--add-exports", "java.base/jdk.internal.misc=ALL-UNNAMED",
            f"-Djava.library.path={natives}", f"-Dorg.lwjgl.system.SharedLibraryExtractPath={natives}", f"-Djna.tmpdir={natives}",
            "-cp", os.pathsep.join(map(str, cp)), meta["mainClass"], "--username", "KovaTest", "--version", VERSION,
            "--gameDir", str(game), "--assetsDir", str(MODRINTH / "meta/assets"), "--assetIndex", meta["assetIndex"]["id"],
            "--uuid", "00000000000000000000000000000000", "--accessToken", "0", "--versionType", "release",
            "--width", "1280", "--height", "720", "--quickPlaySingleplayer", "test"]
    natives.mkdir()
    log = game / "out.txt"
    with open(log, "w") as out:
        try:
            code = subprocess.run(args, cwd=game, stdout=out, stderr=subprocess.STDOUT, timeout=timeout).returncode
            print("exit code", code)
        except subprocess.TimeoutExpired:
            print("TIMED OUT")
    text = log.read_text(errors="replace")
    return text, computer


def main():
    test_jar = ROOT / ".emu/kovatest.jar"
    if NAME == "mc":
        compile_jar(ROOT / "addon/src", ROOT / "addon/resources", JAR)
        compile_jar(ROOT / "addon/test/src", ROOT / "addon/test/resources", test_jar, os.pathsep + str(JAR))

    text, computer = launch(NAME, [] if CONTROL else [JAR, TOM, test_jar], LOGGER, 40 if CONTROL else 90)
    if CONTROL:
        print("reached the world" if "joined the game" in text else "DIED EARLY")
        return
    results = [l[l.index("KOVATEST"):] for l in text.splitlines() if "KOVATEST" in l]
    print("\n".join(results))
    events = computer / "events.txt"
    pressed = events.read_text() if events.exists() else ""
    print("--- events\n" + (pressed or "none"))
    if ",true,}" not in pressed.replace(" ", ""):
        results.append("KOVATEST FAIL no held-key repeat reached the computer")
        print(results[-1])
    if not any("done" in r for r in results) or any("FAIL" in r for r in results):
        print("--- log\n" + "\n".join(text.splitlines()[-40:]))
        sys.exit(1)


if __name__ == "__main__":
    main()
