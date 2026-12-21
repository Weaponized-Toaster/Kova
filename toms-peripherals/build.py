"""Build toms-peripherals/build/toms_peripherals_fabric-26.3-1.3.1-kova.jar with plain javac, like addon/build.py."""
import os, subprocess, sys, zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "addon"))
from build import CACHE, LIBS, MODRINTH, compile_jar

JAR = HERE / "build/toms_peripherals_fabric-26.3-1.3.1-kova.jar"


def build():
    widened = CACHE / "widened"
    asm = os.pathsep.join(str(p) for p in (LIBS / "org/ow2/asm/asm").glob("9.*/*.jar"))
    subprocess.run(["java", "-cp", asm, str(HERE / "Widen.java"), str(HERE / "resources/toms_peripherals.accesswidener"),
                    str(MODRINTH / "meta/versions/26.3-0.20.1/26.3-0.20.1.jar"), str(widened)], check=True)
    lwjgl = "".join(os.pathsep + str(p) for p in (LIBS / "org/lwjgl").rglob("*.jar"))
    compile_jar(HERE / "src", HERE / "resources", JAR, lwjgl, first=str(widened) + os.pathsep)
    with zipfile.ZipFile(JAR, "a") as z:
        z.write(HERE / "LICENSE", "LICENSE_toms_peripherals")


if __name__ == "__main__":
    build()
