"""Package a Windows portable preview without copying local application data."""

import argparse
import hashlib
import os
from pathlib import Path
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parent.parent
RELEASE = ROOT / "target" / "release"
OUTPUT = ROOT / "release-artifacts"
WEBVIEW = Path(os.environ.get("PORTABLE_WEBVIEW2_DIR", r"E:\gadgets\_tools\portable\webview2-fixed-133.0.3065.92-x64\Microsoft.WebView2.FixedVersionRuntime.133.0.3065.92.x64"))
EXCLUDED_COMPONENTS = {"data", ".config", ".git", "node_modules", "target", "build-logs", "release-artifacts", "__pycache__"}


def add_tree(archive, directory, prefix):
    for path in sorted(directory.rglob("*")):
        if path.is_symlink() or (path.exists() and path.is_junction()):
            raise RuntimeError(f"Refusing link: {path}")
        if path.is_file():
            archive.write(path, (Path(prefix) / path.relative_to(directory)).as_posix())


def validate(path, forbidden):
    with zipfile.ZipFile(path) as archive:
        for item in archive.infolist():
            parts = Path(item.filename).parts
            if any(part.lower() in forbidden for part in parts):
                raise RuntimeError(f"Forbidden path in archive: {item.filename}")
        bad = archive.testzip()
        if bad:
            raise RuntimeError(f"Archive integrity failed: {bad}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lite", action="store_true", help="Build only the package that uses system WebView2")
    parser.add_argument("--output-dir", type=Path, default=OUTPUT, help="Directory for release archives")
    args = parser.parse_args()
    output = args.output_dir.resolve()
    output.mkdir(parents=True, exist_ok=True)
    binary = output / "cat-clash-0.1.0-windows-x64-fixed-webview2.zip"
    source = output / "cat-clash-0.1.0-source.zip"
    if args.lite:
        lite = output / "cat-clash-0.1.0-windows-x64-system-webview2.zip"
        if lite.exists():
            raise RuntimeError("Output already exists; refusing to overwrite")
        for name in ("clash-verge.exe", "verge-mihomo.exe", "verge-mihomo-alpha.exe"):
            if not (RELEASE / name).is_file():
                raise RuntimeError(f"Missing release executable: {name}")
        if not (RELEASE / "resources").is_dir():
            raise RuntimeError("Release resources are missing")
        with zipfile.ZipFile(lite, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=True) as z:
            for name in ("clash-verge.exe", "verge-mihomo.exe", "verge-mihomo-alpha.exe"):
                z.write(RELEASE / name, name)
            add_tree(z, RELEASE / "resources", "resources")
            z.write(ROOT / "LICENSE", "LICENSE")
            z.writestr("README.txt", "Windows x64 portable preview. Requires the system Microsoft WebView2 Runtime; this package does not contain WebView2. The application creates data/ beside the executable. TUN/service and multi-instance verification is incomplete. Source is distributed separately.\n")
        validate(lite, EXCLUDED_COMPONENTS | {"webview2"})
        digest = hashlib.sha256()
        with lite.open("rb") as f:
            for chunk in iter(lambda: f.read(1024 * 1024), b""):
                digest.update(chunk)
        print(f"{digest.hexdigest()}  {lite.name} ({lite.stat().st_size} bytes)")
        return
    if binary.exists() or source.exists():
        raise RuntimeError("Output already exists; refusing to overwrite")
    for name in ("clash-verge.exe", "verge-mihomo.exe", "verge-mihomo-alpha.exe"):
        if not (RELEASE / name).is_file():
            raise RuntimeError(f"Missing release executable: {name}")
    if not (WEBVIEW / "msedgewebview2.exe").is_file():
        raise RuntimeError("Fixed WebView2 runtime is missing")
    if not (RELEASE / "resources").is_dir():
        raise RuntimeError("Release resources are missing")

    with zipfile.ZipFile(binary, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=True) as z:
        for name in ("clash-verge.exe", "verge-mihomo.exe", "verge-mihomo-alpha.exe"):
            z.write(RELEASE / name, name)
        add_tree(z, RELEASE / "resources", "resources")
        add_tree(z, WEBVIEW, "webview2")
        z.write(ROOT / "LICENSE", "LICENSE")
        z.writestr("README.txt", "Windows x64 portable preview. The application creates data/ beside the executable. This preview has not completed TUN/service and multi-instance verification. Source is distributed separately.\n")
    validate(binary, EXCLUDED_COMPONENTS)

    listing = subprocess.check_output(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], cwd=ROOT)
    paths = sorted(set(os.fsdecode(part) for part in listing.split(b"\0") if part))
    with zipfile.ZipFile(source, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=True) as z:
        for name in paths:
            path = ROOT / name
            parts = Path(name).parts
            if any(part.lower() in EXCLUDED_COMPONENTS for part in parts) or any(part.lower().startswith(".env") for part in parts):
                raise RuntimeError(f"Refusing sensitive or generated source path: {name}")
            if path.is_symlink() or (path.exists() and path.is_junction()):
                raise RuntimeError(f"Refusing link: {name}")
            if path.is_file():
                z.write(path, "source/" + Path(name).as_posix())
    validate(source, EXCLUDED_COMPONENTS)

    for path in (binary, source):
        digest = hashlib.sha256()
        with path.open("rb") as f:
            for chunk in iter(lambda: f.read(1024 * 1024), b""):
                digest.update(chunk)
        print(f"{digest.hexdigest()}  {path.name} ({path.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
