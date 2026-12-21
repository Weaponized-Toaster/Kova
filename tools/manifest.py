"""Write files.txt, the list of files that Installer.lua downloads. tools/test.py does this on every run."""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def checksum(data):
    total = 0
    for byte in data:
        total = (total * 31 + byte) % 2**32
    return total


def write():
    src, lines = ROOT / "src", []
    for path in sorted((p for p in src.rglob("*") if p.is_file()), key=lambda p: p.name == "startup.lua"):  # startup last
        data = path.read_bytes()
        assert b"\r" not in data, f"{path} has Windows line endings, which GitHub would change"
        lines.append(f"{checksum(data)} {len(data)} {path.relative_to(src).as_posix()}\n")
    (ROOT / "files.txt").write_text("".join(lines), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    write()
