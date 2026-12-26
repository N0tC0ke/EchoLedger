"""Run independent Lua simulations, optionally including local client checks."""
import argparse
import os
import re
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET
from zipfile import ZipInfo, ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "EchoLedger"


def sources():
    toc = ADDON / "EchoLedger.toc"
    entries = [line.strip().replace("\\", "/") for line in toc.read_text(encoding="utf-8-sig").splitlines()
               if line.strip() and not line.lstrip().startswith("#")]
    if any(not re.fullmatch(r"(?:UI/)?[A-Za-z0-9_]+\.lua", name) for name in entries):
        raise SystemExit("Unexpected manifest path")
    if len(set(name.lower() for name in entries)) != len(entries):
        raise SystemExit("Duplicate manifest entry")
    actual = {p.relative_to(ADDON).as_posix() for p in ADDON.rglob("*.lua")}
    if actual != set(entries):
        raise SystemExit(f"Manifest mismatch: {sorted(actual ^ set(entries))}")
    ET.parse(ADDON / "Bindings.xml")
    files = [toc, ADDON / "Bindings.xml", *(ADDON / entry for entry in entries)]
    for path in files:
        if not path.is_file() or path.resolve() != path:
            raise SystemExit(f"Missing or invalid addon file {path}")
    for name in ("Controls", "Prism", "Aurora", "Ranks", "Themes", "WildThemes", "Motion"):
        path = ADDON / (name + ".tga")
        if not path.is_file() or path.resolve() != path:
            raise SystemExit(f"Missing or invalid media {path}")
        files.append(path)
    return files


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--client", action="store_true", help="Include local patch-4.MPQ integration tests")
    parser.add_argument("--package", action="store_true", help="Write dist/EchoLedger-Addon.zip after tests")
    options = parser.parse_args()
    files = sources()
    tests = sorted((ROOT / "tests").glob("test_*.py"))
    if not options.client:
        tests = [t for t in tests if t.name != "test_quest_guard.py" and not t.name.startswith("test_client_")]
    if not tests:
        raise SystemExit("No tests discovered")
    failures = []
    for path in tests:
        result = subprocess.run([sys.executable, "-B", "-X", "utf8", str(path)], cwd=ROOT,
                                capture_output=True, encoding="utf-8", errors="replace",
                                env={**os.environ, "PYTHONOPTIMIZE": ""}, timeout=120)
        if result.returncode:
            failures.append(path.name)
            print(result.stdout, result.stderr, file=sys.stderr)
        print("FAIL" if result.returncode else "PASS", path.stem, flush=True)
    if failures:
        raise SystemExit("Failed tests: " + ", ".join(failures))
    print(f"{len(tests)} test files passed")
    if options.package:
        out = ROOT / "dist" / "EchoLedger-Addon.zip"
        out.parent.mkdir(exist_ok=True)
        with ZipFile(out, "w", ZIP_DEFLATED) as z:
            for path in files:
                entry = ZipInfo(path.relative_to(ROOT).as_posix())
                entry.create_system = 3
                entry.external_attr = 0o100644 << 16
                z.writestr(entry, path.read_bytes(), compress_type=ZIP_DEFLATED)
        with ZipFile(out) as z:
            for path in files:
                if z.read(path.relative_to(ROOT).as_posix()) != path.read_bytes():
                    raise SystemExit(f"Package mismatch: {path.name}")
        print(out)


if __name__ == "__main__":
    main()
