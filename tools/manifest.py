"""Write files.txt and dev/files.txt, the lists of files that Installer.lua downloads, and give the website's files their version.
tools/test.py does this on every run."""
import hashlib
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ORDER = {"startup.lua": 1, "version.txt": 2}  # written last, so an interrupted update is offered again


def checksum(data):
    total = 0
    for byte in data:
        total = (total * 31 + byte) % 2**32
    return total


def write():
    listing(ROOT / "src", ROOT / "files.txt")
    listing(ROOT / "dev", ROOT / "dev/files.txt")


def listing(src, out):
    lines = []
    for path in sorted((p for p in src.rglob("*") if p.is_file() and p != out), key=lambda p: (ORDER.get(p.name, 0), p.as_posix())):
        data = path.read_bytes()
        assert b"\r" not in data, f"{path} has Windows line endings, which GitHub would change"
        lines.append(f"{checksum(data)} {len(data)} {path.relative_to(src).as_posix()}\n")
    out.write_text("".join(lines), encoding="utf-8", newline="\n")


def version_site():
    """Browsers keep files for 10 minutes. With ?v= in their addresses, a new page never runs with old scripts."""
    link = re.compile(r"""(["'](?:\./)?[a-z]+\.(?:js|css))(?:\?v=[0-9a-f]+)?(?=["'])""")
    docs = ROOT / "docs"
    files = {p: p.read_text(encoding="utf-8") for ext in ("html", "js", "css") for p in sorted(docs.glob(f"*.{ext}"))}
    plain = {p: link.sub(r"\1", text) for p, text in files.items()}
    version = hashlib.sha256("".join(plain[p] for p in plain if p.suffix != ".html").encode()).hexdigest()[:8]
    for p, text in plain.items():
        new = link.sub(rf"\1?v={version}", text)
        if new != files[p]:
            p.write_text(new, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    write()
    version_site()
