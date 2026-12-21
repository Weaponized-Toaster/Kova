"""Install Kova: src/ onto computer 0 in the beepboop world, and the two mods into the mods folder.

Settings (kova_data) and other files on the computer are kept. Build the mods first with addon/build.py and toms-peripherals/build.py.
"""
import os, shutil
from pathlib import Path

SRC = Path(__file__).resolve().parent.parent / "src"
PROFILE = Path(os.environ["APPDATA"]) / "ModrinthApp/profiles/CC_ Tweaked"
COMPUTER = PROFILE / "saves/beepboop/computercraft/computer/0"
MODS = [SRC.parent / "addon/build/kova-keyboard-1.0.0.jar",
        SRC.parent / "toms-peripherals/build/toms_peripherals_fabric-26.3-1.3.1-kova.jar"]

startup = COMPUTER / "startup.lua"
if startup.exists() and "/kova/main.lua" not in startup.read_text(encoding="utf-8"):
    raise SystemExit(f"{startup} is not Kova's. Move it first.")
if (COMPUTER / "kova").exists():
    shutil.rmtree(COMPUTER / "kova")
shutil.copytree(SRC, COMPUTER, dirs_exist_ok=True)
print("Installed Kova. Hold Ctrl+R on the computer to restart it.")
for mod in MODS:
    target = PROFILE / "mods" / mod.name
    if not target.exists() or target.read_bytes() != mod.read_bytes():
        # Swapping the whole file fails while Minecraft has it open; copying over it would not.
        new = PROFILE / (mod.name + ".new")
        shutil.copy(mod, new)
        try:
            os.replace(new, target)
        except PermissionError:
            new.unlink()
            print(f"{mod.name} is in use. Close Minecraft and run this again to update it.")
        else:
            print(f"Installed {mod.name}. Restart Minecraft to load it.")
