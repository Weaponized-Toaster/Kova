"""Write files.txt, the list of files that Installer.lua downloads. tools/test.py does this on every run."""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ORDER = {"startup.lua": 1, "version.txt": 2}  # written last, so an interrupted update is offered again


def checksum(data):
    total = 0
    for byte in data:
        total = (total * 31 + byte) % 2**32
    return total


def write():
    src, lines = ROOT / "src", []
    for path in sorted((p for p in src.rglob("*") if p.is_file()), key=lambda p: (ORDER.get(p.name, 0), p.as_posix())):
        data = path.read_bytes()
        assert b"\r" not in data, f"{path} has Windows line endings, which GitHub would change"
        lines.append(f"{checksum(data)} {len(data)} {path.relative_to(src).as_posix()}\n")
    (ROOT / "files.txt").write_text("".join(lines), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    write()
