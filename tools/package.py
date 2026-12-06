"""Build our addon and its reviewed small data packs, without external addon dependencies."""
from pathlib import Path
import hashlib
import json
import re
import zipfile

ROOT = Path(__file__).resolve().parents[1]


def validate_public(root):
    # Public releases must not acquire the personal paid catalog on a later update.
    if (root / "QuestPilot/Media/Farming").exists():
        raise ValueError("Purchased farming media must not enter a public package")
    expected = {
        "Farming.lua": b'local_,Q=...Q.FarmingData={version="public",author="",url="",cards={},publicUnavailable=true}',
        "FarmingEnglish.lua": b'local_,Q=...Q.FarmingEnglish={}Q.FarmingEnglishNPCs={}',
    }
    for name, value in expected.items():
        data = (root / "QuestPilot/Data" / name).read_bytes()
        compact = re.sub(rb"\s+", b"", re.sub(rb"--[^\n]*", b"", data))
        if compact != value:
            raise ValueError("Public farming data changed; review redistribution before packaging")


def main():
    validate_public(ROOT)
    toc = (ROOT / "QuestPilot/QuestPilot.toc").read_text(encoding="utf-8")
    version = re.search(r"^## Version: ([a-zA-Z0-9.-]+)$", toc, re.M).group(1)
    sources = sorted((ROOT / "QuestPilot").rglob("*"))
    files = {}
    for path in sources:
        if path.is_symlink():
            raise ValueError("Symlinks are not release sources")
        own_image = path.suffix == ".tga" and path.parent == ROOT / "QuestPilot/Media/Icons"
        if path.is_file() and (path.suffix in {".lua", ".toc"} or own_image or path.parent.name=="licenses" and path.suffix==".txt"):
            files[path.relative_to(ROOT).as_posix()] = path.read_bytes()
    for name in ("README.md", "LICENSE", "NOTICE.md"):
        files["QuestPilot/" + name] = (ROOT / name).read_bytes()
    for path in sorted((ROOT / "docs").glob("*.md")):
        files["QuestPilot/docs/" + path.name] = path.read_bytes()
    for line in toc.splitlines():
        if line.strip() and not line.startswith("#"):
            assert "QuestPilot/" + line.strip() in files, f"TOC module missing: {line}"
    checksums = {name: hashlib.sha256(data).hexdigest() for name, data in files.items()}
    files["QuestPilot/MANIFEST.json"] = json.dumps({"version": version, "sha256": checksums}, indent=2).encode()
    destination = ROOT / "dist"
    destination.mkdir(exist_ok=True)
    path = destination / f"QuestPilot-{version}.zip"
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for name, data in sorted(files.items()):
            info = zipfile.ZipInfo(name, date_time=(2026, 9, 23, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(info, data)
    with zipfile.ZipFile(path) as archive:
        assert archive.testzip() is None
        for name, checksum in checksums.items():
            assert hashlib.sha256(archive.read(name)).hexdigest() == checksum
    (destination / "QuestPilot.zip").write_bytes(path.read_bytes())
    print(f"{path}\nSHA256 {hashlib.sha256(path.read_bytes()).hexdigest()}\n{len(files)} files; dependency not bundled")


if __name__ == "__main__":
    main()
