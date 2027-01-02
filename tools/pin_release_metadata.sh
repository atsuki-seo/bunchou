#!/usr/bin/env bash
# Point README, Homebrew, and WinGet metadata at a published tag and SHA256SUMS.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
TAG=${1:-}
SUMS=${2:-}
if [[ -z "$TAG" || -z "$SUMS" || ! -f "$SUMS" ]]; then
  echo "usage: tools/pin_release_metadata.sh vX.Y.Z path/to/SHA256SUMS" >&2
  exit 2
fi
if [[ "$TAG" != v* ]]; then
  echo "release tag must start with v: $TAG" >&2
  exit 1
fi

python3 - "$ROOT" "$TAG" "$SUMS" <<'PY'
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
tag = sys.argv[2]
version = tag[1:]
sums_path = pathlib.Path(sys.argv[3])
hashes = {}
for line in sums_path.read_text().splitlines():
    if not line.strip():
        continue
    digest, name = line.split()
    hashes[name] = digest.lower()

needed = [
    "bunchou-linux-x86_64.tar.gz",
    "bunchou-linux-aarch64.tar.gz",
    "bunchou-macos-arm64.tar.gz",
    "bunchou-windows-x86_64.zip",
    "bunchou-windows-aarch64.zip",
]
missing = [name for name in needed if name not in hashes]
if missing:
    raise SystemExit("SHA256SUMS missing: " + ", ".join(missing))

def write(path: pathlib.Path, text: str) -> None:
    path.write_text(text)

readme = (root / "README.md").read_text()
readme = re.sub(r"releases/download/v[^/]+/", f"releases/download/{tag}/", readme)
write(root / "README.md", readme)

formula = (root / "packaging/homebrew/bunchou.rb").read_text()
formula = re.sub(r'version "[^"]+"', f'version "{version}"', formula, count=1)
formula = re.sub(r"releases/download/v[^/]+/", f"releases/download/{tag}/", formula)
replacements = {
    "bunchou-macos-arm64.tar.gz": hashes["bunchou-macos-arm64.tar.gz"],
    "bunchou-linux-x86_64.tar.gz": hashes["bunchou-linux-x86_64.tar.gz"],
    "bunchou-linux-aarch64.tar.gz": hashes["bunchou-linux-aarch64.tar.gz"],
}
for name, digest in replacements.items():
    formula = re.sub(
        rf'(url "[^"]*{re.escape(name)}"\n\s*sha256 ")[0-9a-fA-F]+(")',
        rf"\g<1>{digest}\2",
        formula,
        count=1,
    )
write(root / "packaging/homebrew/bunchou.rb", formula)

version_swift = root / "Sources/bunchou/Version.swift"
version_text = version_swift.read_text()
version_text = re.sub(
    r'static let version = "[^"]+"',
    f'static let version = "{version}"',
    version_text,
    count=1,
)
write(version_swift, version_text)

for rel in [
    "packaging/winget/AtsukiSeo.Bunchou.yaml",
    "packaging/winget/AtsukiSeo.Bunchou.locale.en-US.yaml",
    "packaging/winget/AtsukiSeo.Bunchou.installer.yaml",
]:
    path = root / rel
    text = path.read_text()
    text = re.sub(r"PackageVersion: .*", f"PackageVersion: {version}", text)
    text = re.sub(r"releases/download/v[^/]+/", f"releases/download/{tag}/", text)
    write(path, text)

installer = (root / "packaging/winget/AtsukiSeo.Bunchou.installer.yaml").read_text()
for name in ["bunchou-windows-x86_64.zip", "bunchou-windows-aarch64.zip"]:
    installer = re.sub(
        rf'(InstallerUrl: [^\n]*{re.escape(name)}\n\s*InstallerSha256: )[0-9A-Fa-f]+',
        rf"\g<1>{hashes[name].upper()}",
        installer,
        count=1,
    )
write(root / "packaging/winget/AtsukiSeo.Bunchou.installer.yaml", installer)
print(f"pinned metadata to {tag}")
PY

"$ROOT/tools/check_release_checksums.sh" "$SUMS"
