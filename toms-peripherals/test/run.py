"""Test the ported mod in the real game, on a copy of the beepboop world. Opens a Minecraft window; keep it focused."""
import os, re, shutil, sys
from pathlib import Path

PORT = Path(__file__).resolve().parents[1]
ROOT = PORT.parent
sys.path[:0] = [str(PORT), str(ROOT / "addon"), str(ROOT / "addon/test")]
import importlib.util

spec = importlib.util.spec_from_file_location("port_build", PORT / "build.py")
port = importlib.util.module_from_spec(spec)
spec.loader.exec_module(port)
from build import JAR as KEYBOARD, compile_jar
import run as game

port.build()
test_jar = ROOT / ".emu/tomtest.jar"
widened = str(ROOT / ".emu/widened") + os.pathsep
compile_jar(PORT / "test/src", PORT / "test/resources", test_jar, os.pathsep + str(port.JAR), first=widened)
tile = (PORT / "test/tile.png").read_bytes()
text, computer = game.launch("tommc", [KEYBOARD, port.JAR, test_jar], (PORT / "test/test.lua").read_text(), files={"tile.png": tile})
lines = [l[l.index("TOMTEST"):] for l in text.splitlines() if "TOMTEST" in l]
results = computer / "results.txt"
lua = results.read_text().splitlines() if results.exists() else ["FAIL no results from the computer"]
EXPECTED = ["key_up", "char", "key"], ["touch", "mouse_enter", "mouse_move", "mouse_click", "mouse_up", "mouse_scroll", "mouse_exit"]
for kind, names in zip(("tm_keyboard_", "tm_monitor_"), EXPECTED):
    for name in names:
        if not any(f'"{kind}{name}"' in l for l in lua):
            lua.append(f"FAIL no {kind}{name} event")
if 'event {"tm_keyboard_key","front",87,true,}' not in lua:
    lua.append("FAIL no held-key repeat")
if sum("tm_keyboard_key_up" in l for l in lua) != 3:
    lua.append("FAIL a key stayed down after the keyboard closed")
print("\n".join(lines + ["--- computer"] + lua))
print("--- log lines about the mod")
print("\n".join(l[:300] for l in text.splitlines() if re.search(r"toms_peripherals|com\.tom|/ERROR|Couldn't|Missing (model|texture)", l) and "TOMTEST" not in l)[:6000])
if "TOMTEST done" not in lines or any(" FAIL " in l for l in lines) or any(l.startswith("FAIL") for l in lua):
    print("--- log end\n" + "\n".join(text.splitlines()[-40:]))
    sys.exit(1)
