#!/usr/bin/env bash
# Install the Swift 6.4.3 toolchain from swift.org on Linux or Windows.
set -euo pipefail

VERSION=6.4.3
UNAME=$(uname -s)

add_path() {
  local bindir=$1
  export PATH="$bindir:$PATH"
  if [[ -n "${GITHUB_PATH:-}" ]]; then
    echo "$bindir" >> "$GITHUB_PATH"
  fi
}

linux_install() {
  local tar="swift-${VERSION}-RELEASE-ubuntu24.04.tar.gz"
  local url="https://download.swift.org/swift-${VERSION}-release/ubuntu2404/swift-${VERSION}-RELEASE/${tar}"
  local dest="${RUNNER_TEMP:-/tmp}/swift-${VERSION}"
  mkdir -p "$dest"
  curl -fL --retry 3 -o "$dest/$tar" "$url"
  curl -fL --retry 3 -o "$dest/$tar.sig" "$url.sig"
  export GNUPGHOME="$dest/gnupg"
  mkdir -p "$GNUPGHOME"
  chmod 700 "$GNUPGHOME"
  curl -fsSL https://swift.org/keys/all-keys.asc | gpg --import -
  gpg --verify "$dest/$tar.sig" "$dest/$tar"
  tar -C "$dest" -xzf "$dest/$tar"
  local root
  root=$(find "$dest" -mindepth 1 -maxdepth 1 -type d -name "swift-${VERSION}-RELEASE-ubuntu24.04" | head -1)
  if [[ -z "$root" || ! -x "$root/usr/bin/swift" ]]; then
    echo "swift toolchain missing after extract" >&2
    exit 1
  fi
  add_path "$root/usr/bin"
}

windows_install() {
  local exe="swift-${VERSION}-RELEASE-windows10.exe"
  local url="https://download.swift.org/swift-${VERSION}-release/windows10/swift-${VERSION}-RELEASE/${exe}"
  local dest="${RUNNER_TEMP:-/tmp}/swift-${VERSION}"
  local expect="a4f1369833f77de28dbac998c8debe1c1d6044410dc6380238ae61a0d7ce5f77"
  mkdir -p "$dest"
  echo "downloading $url"
  curl -fL --retry 3 -o "$dest/$exe" "$url"
  echo "download done"
  local got
  got=$(sha256sum "$dest/$exe" | tr -d '\r' | awk '{print $1}')
  got=${got#\\}
  if [[ "$got" != "$expect" ]]; then
    echo "SHA-256 mismatch for $exe: $got" >&2
    exit 1
  fi
  echo "SHA-256 ok $got"
  local log="$dest/install.log"
  echo "starting installer /quiet /norestart /log $log"
  # Git Bash rewrites /quiet into a path under the Git install directory.
  set +e
  MSYS2_ARG_CONV_EXCL='*' "$dest/$exe" /quiet /norestart /log "$log"
  local installer_exit=$?
  set -e
  echo "installer exit $installer_exit"
  if [[ -f "$log" ]]; then
    tail -n 40 "$log" || true
  fi
  if [[ "$installer_exit" -ne 0 && "$installer_exit" -ne 3010 ]]; then
    exit "$installer_exit"
  fi
  local appdata="${LOCALAPPDATA:-}"
  if [[ -z "$appdata" && -n "${USERPROFILE:-}" ]]; then
    appdata="${USERPROFILE}/AppData/Local"
  fi
  local bindir=""
  if [[ -n "$appdata" ]]; then
    bindir=$(find "$appdata/Programs/Swift" -type f -name 'swift.exe' 2>/dev/null | head -1 | xargs dirname || true)
  fi
  if [[ -z "$bindir" ]]; then
    bindir=$(find "/c/Users" -type f -name 'swift.exe' 2>/dev/null | head -1 | xargs dirname || true)
  fi
  if [[ -z "$bindir" ]]; then
    echo "swift.exe missing after installer" >&2
    exit 1
  fi
  add_path "$bindir"
}

case "$UNAME" in
  Linux) linux_install ;;
  MINGW*|MSYS*|CYGWIN*|Windows_NT) windows_install ;;
  *)
    echo "unsupported OS $UNAME" >&2
    exit 2
    ;;
esac

swift --version
