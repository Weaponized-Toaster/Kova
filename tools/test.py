"""Run Kova's tests on the real CC:T engine taken from the installed mod.

    python tools/test.py            all tests, in parallel
    python tools/test.py home pad   only these
    python tools/test.py online     installs the published version from GitHub

Screenshots go to .emu/shots. The Minecraft world is never touched.
"""
import os, shutil, subprocess, sys, zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import manifest

ROOT = Path(__file__).resolve().parent.parent
MODRINTH = Path(os.environ["APPDATA"]) / "ModrinthApp"
MOD = MODRINTH / "profiles/CC_ Tweaked/mods/cc-tweaked-26.3-fabric-1.122.0.jar"
CACHE = ROOT / ".emu"
TOM = ROOT / "toms-peripherals"
LIBS = ["com/google/guava/guava/33.6.0-jre", "com/google/guava/failureaccess/1.0.3", "it/unimi/dsi/fastutil/8.5.18",
        "org/slf4j/slf4j-api/2.0.17", "org/ow2/asm/asm/9.10.1"]


def classpath():
    mod = CACHE / "mod"
    if not (mod / "done").exists():
        with zipfile.ZipFile(MOD) as z:
            for n in z.namelist():
                if n.startswith(("dan200/", "data/computercraft/lua/", "META-INF/jars/cobalt")) or n.endswith("gui/term_font.png"):
                    z.extract(n, mod)
        (mod / "done").touch()
    jars = [mod, *mod.glob("META-INF/jars/*.jar")]
    for lib in LIBS:
        jars += (MODRINTH / "meta/libraries" / lib).glob("*.jar")
    jars += (MODRINTH / "meta/libraries/io/netty").glob("*/4.2.16.Final/*.jar")
    return os.pathsep.join(map(str, jars))


def main():
    sys.stdout.reconfigure(errors="replace")
    manifest.write()
    manifest.version_site()
    subprocess.run(["node", ROOT / "tools/robot.mjs", "own"], check=True)  # keeps Kova's games on the website up to date
    cp, out = classpath(), CACHE / "classes"
    out.mkdir(parents=True, exist_ok=True)
    subprocess.run(["javac", "-nowarn", "-proc:none", "-cp", cp, "-sourcepath", str(TOM / "src"), "-d", str(out), str(ROOT / "tools/emu/Emu.java")], check=True)
    names = sys.argv[1:] or sorted(p.stem for p in (ROOT / "tests").glob("*.txt") if not p.stem.startswith("online"))

    def run(name):
        work = CACHE / "work" / name
        shutil.rmtree(work, ignore_errors=True)
        shutil.copytree(ROOT / "src", work / "computer")
        shutil.copytree(ROOT / "src/kova/carts/snake", work / "snakecart")
        shutil.copytree(ROOT / "src/kova/carts/tunnel", work / "tunnel")
        shutil.copytree(ROOT / "games", work / "games")
        if name.startswith("dev"):
            shutil.copytree(ROOT / "dev", work / "computer/kova/dev")
        if name in ("install", "update", "gpuupdate"):
            shutil.copytree(ROOT / "src", work / "computer/server/src")
            shutil.copytree(ROOT / "dev", work / "computer/server/dev")
            for file in ("Installer.lua", "files.txt"):
                shutil.copy(ROOT / file, work / "computer/server")
        if name == "verify":
            shutil.copy(ROOT / "tests/verify/cases.txt", work / "computer")
        extra = ROOT / "tests" / name
        if extra.is_dir():
            shutil.copytree(extra, work, dirs_exist_ok=True)
        lua = CACHE / "mod/data/computercraft/lua"
        font = CACHE / "mod/assets/computercraft/textures/gui/term_font.png"
        try:
            r = subprocess.run(["java", "-cp", os.pathsep.join((str(out), str(TOM / "resources"), cp)), "Emu", str(lua), str(font), str(work),
                                str(ROOT / "tests" / f"{name}.txt"), str(CACHE / "shots")],
                               capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=60)
            err = "\n".join(l for l in r.stderr.splitlines() if "SLF4J" not in l)
            return name, r.returncode, r.stdout + err
        except subprocess.TimeoutExpired as e:
            return name, 1, f"TIMED OUT\n{e.stdout}"

    failed = 0
    with ThreadPoolExecutor(4) as pool:
        for name, code, text in pool.map(run, names):
            failed += code != 0
            print(f"=== {name}: {'pass' if code == 0 else 'FAIL'}\n{text.strip()}")
    if "verify" in names:
        for script in ("kova", "robot"):
            failed += subprocess.run(["node", ROOT / f"tests/node/{script}.test.mjs"]).returncode != 0
    sys.exit(1 if failed else 0)


main()
