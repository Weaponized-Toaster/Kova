"""Play Kova in the real game on a GPU wall and on the advanced monitor, on a copy of the beepboop world.

Opens a Minecraft window for about a minute; keep it focused. Build both mods first. Pictures: .emu/kovamc/screenshots.
Disk 93 is the KovaLink 3D game that "python tools/test.py devlink3d" builds: run that first.
"python run.py dev" makes a game with Kova Dev instead. Pictures: .emu/devmc/screenshots.
"""
import os, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path[:0] = [str(ROOT / "addon"), str(ROOT / "addon/test")]
from build import JAR as KEYBOARD, compile_jar
import run as game

TOM = ROOT / "toms-peripherals/build/toms_peripherals_fabric-26.3-1.3.1-kova.jar"
test_jar = ROOT / ".emu/kovagame.jar"
compile_jar(HERE / "src", HERE / "resources", test_jar, os.pathsep + str(KEYBOARD) + os.pathsep + str(TOM), first=str(ROOT / ".emu/widened") + os.pathsep)
files = {}
if "dev" in sys.argv:
    os.environ["KOVA_TEST"] = "dev" # read by AutoTest.java
    for f in (ROOT / "dev").rglob("*.l*"):
        files[f"kova/dev/{f.relative_to(ROOT / 'dev').as_posix()}"] = f.read_bytes()
    text, computer = game.launch("devmc", [KEYBOARD, TOM, test_jar], 'shell.run("/kova/main.lua")\n', files=files)
    lines = [l[l.index("KOVATEST"):] for l in text.splitlines() if "KOVATEST" in l]
    made = computer / "kova_games/Real Game"
    code = (made / "main.lua").read_text() if (made / "main.lua").exists() else ""
    linked = computer / "kova_games/Linked/main.lua"
    linked = linked.read_text() if linked.exists() else ""
    for what, ok in (("the typed line was saved", code.startswith("\n-- typed in game-- A player to move")),
                     ("the dropped file arrived", (made / "extra.lua").exists() and (made / "extra.lua").read_text() == "return 5"),
                     ("KovaLink: a node added with the mouse is joined", "k.play(" in linked and "on.start_1" in linked),
                     ("a dropped .kova file became a game", (computer / "kova_games/Friend/main.lua").exists())):
        lines.append(f"KOVATEST {'ok' if ok else 'FAIL'} {what}")
    print("\n".join(lines))
    if "KOVATEST done" not in lines or any(" FAIL " in l for l in lines):
        print(code[:200] + "\n--- log end\n" + "\n".join(text.splitlines()[-40:]))
        sys.exit(1)
    sys.exit()
cubes = ROOT / ".emu/work/devlink3d/computer/kova_games/Cubes"
if not (cubes / "main.lua").exists():
    sys.exit("Run python tools/test.py devlink3d first: it builds the 3D game for disk 93.")
for number, cart in ((90, ROOT / "tests/gpucart/demo"), (91, ROOT / "src/kova/carts/snake"), (92, ROOT / "src/kova/carts/tunnel"),
                     (93, cubes)):
    for f in cart.iterdir():
        files[f"../../disk/{number}/{f.name}"] = f.read_bytes()
text, computer = game.launch("kovamc", [KEYBOARD, TOM, test_jar], (HERE / "startup.lua").read_text(), files=files)
lines = [l[l.index("KOVATEST"):] for l in text.splitlines() if "KOVATEST" in l]
results = computer / "results.txt"
lua = results.read_text() if results.exists() else ""
statuses = [l.split("status ")[1] for l in lua.splitlines() if "status " in l]
fps = [float(l.split("fps ")[1]) for l in lua.splitlines() if "fps " in l]
for what, ok in (("uses the GPU wall", "Playing on the GPU screen, 5 by 4." in statuses),
                 ("falls back to the advanced monitor", statuses[-1:] == ["Playing on the monitor."]),
                 ("a click on the wall arrives", "tm_monitor_touch" in lua),
                 ("Kova kept running", "Kova stopped" not in lua),
                 (f"holds at least 18 fps, slowest two seconds {min(fps[2:], default=0)}", min(fps[2:], default=0) >= 18)):
    lines.append(f"KOVATEST {'ok' if ok else 'FAIL'} {what}")
print("\n".join(lines) + "\n--- computer\n" + lua)
if "KOVATEST done" not in lines or any(" FAIL " in l for l in lines):
    print("--- log end\n" + "\n".join(text.splitlines()[-40:]))
    sys.exit(1)
