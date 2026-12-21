"""Build addon/build/kova-keyboard-1.0.0.jar.

Minecraft 26.3 is not obfuscated, so plain javac against the jars Modrinth already
downloaded is enough. No Gradle and no downloads.
"""
import os, shutil, subprocess, zipfile
from pathlib import Path

ADDON = Path(__file__).resolve().parent
CACHE = ADDON.parent / ".emu"
MODRINTH = Path(os.environ["APPDATA"]) / "ModrinthApp"
MODS = MODRINTH / "profiles/CC_ Tweaked/mods"
LIBS = MODRINTH / "meta/libraries"
JAR = ADDON / "build/kova-keyboard-1.0.0.jar"


def classpath():
    api = CACHE / "fapi"
    if not (api / "META-INF/jars").exists():
        with zipfile.ZipFile(MODS / "fabric-api-0.170.0+26.3.jar") as z:
            z.extractall(api, [n for n in z.namelist() if n.startswith("META-INF/jars/")])
    jars = [MODRINTH / "meta/versions/26.3-0.20.1/26.3-0.20.1.jar", MODS / "cc-tweaked-26.3-fabric-1.122.0.jar",
            LIBS / "net/fabricmc/fabric-loader/0.20.1/fabric-loader-0.20.1.jar",
            LIBS / "net/fabricmc/sponge-mixin/0.17.5+mixin.0.8.7/sponge-mixin-0.17.5+mixin.0.8.7.jar"]
    jars += (api / "META-INF/jars").glob("*.jar")
    for lib in ("io/netty", "com/mojang", "org/jspecify", "it/unimi", "com/google", "org/joml", "org/slf4j"):
        jars += (LIBS / lib).rglob("*.jar")
    return os.pathsep.join(map(str, jars))


def compile_jar(src, resources, jar, extra="", first=""):
    classes = jar.parent / (jar.stem + "-classes")
    shutil.rmtree(classes, ignore_errors=True)
    classes.mkdir(parents=True)
    args = classes.parent / "javac.args"
    cp = (first + classpath() + extra).replace("\\", "/")
    args.write_text(f'-proc:none -nowarn -encoding UTF-8 -Xmaxerrs 1000 --release 25 -cp "{cp}" -d "{classes.as_posix()}"\n'
                    + "\n".join(f'"{p.as_posix()}"' for p in Path(src).rglob("*.java")))
    subprocess.run(["javac", f"@{args}"], check=True)
    with zipfile.ZipFile(jar, "w", zipfile.ZIP_DEFLATED) as z:
        for root in (classes, Path(resources)):
            for p in sorted(root.rglob("*")):
                if p.is_file():
                    z.write(p, p.relative_to(root).as_posix())
    shutil.rmtree(classes)
    args.unlink()
    print("Built", jar)


if __name__ == "__main__":
    compile_jar(ADDON / "src", ADDON / "resources", JAR)
