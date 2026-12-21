"""python tools/sheet.py out.png columns shot...: put several test screenshots on one picture."""
import sys
from pathlib import Path
from PIL import Image

shots = Path(__file__).resolve().parent.parent / ".emu/shots"
out, columns, names = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
rows = -(-len(names) // columns)
sheet = Image.new("RGB", (columns * 480, rows * 350))
for i, name in enumerate(names):
    sheet.paste(Image.open(shots / f"{name}.png").convert("RGB").resize((474, 342), Image.NEAREST), (i % columns * 480, i // columns * 350))
sheet.save(shots / out)
