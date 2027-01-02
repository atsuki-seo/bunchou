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

to_unix() {
  local path=${1%$'\r'}
  if command -v cygpath >/dev/null 2>&1; then
    cygpath -u "$path"
  else
    printf '%s\n' "${path//\\//}"
  fi
}

# Why not: a process-substitution find on windows-11-arm stopped the install
# step after listing Toolchains, returned 0, and left swift off PATH.
first_find() {
  local dir=$1
  shift
  local finder=find
  local tmp line=""
  if [[ -x /usr/bin/find ]]; then
    finder=/usr/bin/find
  fi
  tmp=$(mktemp)
  "$finder" "$dir" "$@" -print -quit > "$tmp" || true
  IFS= read -r line < "$tmp" || true
  rm -f "$tmp"
  line=${line%$'\r'}
  printf '%s\n' "$line"
}

windows_swift_exe() {
  local appdata=$1
  local candidate
  for candidate in \
    "$appdata/Programs/Swift/Toolchains/${VERSION}+Asserts/usr/bin/swift.exe" \
    "$appdata/Programs/Swift/Toolchains/${VERSION}/usr/bin/swift.exe"
  do
    if [[ -f "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  if [[ -d "$appdata/Programs/Swift/Toolchains" ]]; then
    first_find "$appdata/Programs/Swift/Toolchains" -type f -name 'swift.exe'
  fi
  return 0
}

linux_install() {
  local arch
  arch=$(uname -m)
  local platform="ubuntu24.04"
  local folder="ubuntu2404"
  if [[ "$arch" == aarch64 || "$arch" == arm64 ]]; then
    platform="ubuntu24.04-aarch64"
    folder="ubuntu2404-aarch64"
  fi
  local tar="swift-${VERSION}-RELEASE-${platform}.tar.gz"
  local url="https://download.swift.org/swift-${VERSION}-release/${folder}/swift-${VERSION}-RELEASE/${tar}"
  local dest="${RUNNER_TEMP:-/tmp}/swift-${VERSION}"
  mkdir -p "$dest"
  curl -fL --retry 3 -o "$dest/$tar" "$url"
  curl -fL --retry 3 -o "$dest/$tar.sig" "$url.sig"
  export GNUPGHOME="$dest/gnupg"
  mkdir -p "$GNUPGHOME"
  chmod 700 "$GNUPGHOME"
  local keys="$dest/swift-keys.asc"
  local keys_url
  local keys_ok=0
  for keys_url in \
    https://www.swift.org/keys/all-keys.asc \
    https://swift.org/keys/all-keys.asc
  do
    if curl -fL --compressed --retry 5 --retry-delay 2 -o "$keys" "$keys_url"; then
      if gzip -t "$keys" >/dev/null 2>&1; then
        gzip -dc "$keys" > "$keys.ascii"
        mv "$keys.ascii" "$keys"
      fi
      if grep -q 'BEGIN PGP PUBLIC KEY BLOCK' "$keys"; then
        keys_ok=1
        break
      fi
    fi
    echo "Swift signing keys from $keys_url were not a PGP key block" >&2
    if [[ -f "$keys" ]]; then
      echo "keys_bytes=$(wc -c < "$keys")" >&2
      head -n 8 "$keys" >&2 || true
    fi
  done
  if [[ "$keys_ok" -ne 1 ]]; then
    echo "Swift signing keys download failed" >&2
    exit 1
  fi
  gpg --import "$keys"
  gpg --verify "$dest/$tar.sig" "$dest/$tar"
  tar -C "$dest" -xzf "$dest/$tar"
  local root
  root=$(find "$dest" -mindepth 1 -maxdepth 1 -type d -name "swift-${VERSION}-RELEASE-${platform}" | head -1)
  if [[ -z "$root" || ! -x "$root/usr/bin/swift" ]]; then
    echo "swift toolchain missing after extract" >&2
    exit 1
  fi
  add_path "$root/usr/bin"
}

windows_install() {
  local arch exe folder expect
  arch=$("$(dirname "$0")/windows_machine.sh")
  if [[ "$arch" == aarch64 || "$arch" == arm64 ]]; then
    exe="swift-${VERSION}-RELEASE-windows10-arm64.exe"
    folder="windows10-arm64"
    expect="ef45204347252878d867549171ad54cb95f26996dbcd3b881a95809b55b914e3"
  else
    exe="swift-${VERSION}-RELEASE-windows10.exe"
    folder="windows10"
    expect="a4f1369833f77de28dbac998c8debe1c1d6044410dc6380238ae61a0d7ce5f77"
  fi
  local url="https://download.swift.org/swift-${VERSION}-release/${folder}/swift-${VERSION}-RELEASE/${exe}"
  local dest="${RUNNER_TEMP:-/tmp}/swift-${VERSION}"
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
  echo "LOCALAPPDATA=${LOCALAPPDATA:-}"
  echo "USERPROFILE=${USERPROFILE:-}"
  local found=""
  local attempt
  if [[ -n "$appdata" ]]; then
    appdata=$(to_unix "$appdata")
    echo "appdata_unix=$appdata"
    if [[ -d "$appdata/Programs/Swift" ]]; then
      ls -la "$appdata/Programs/Swift" || true
    fi
    for attempt in 1 2 3 4 5; do
      found=$(windows_swift_exe "$appdata")
      if [[ -n "$found" && -f "$found" ]]; then
        break
      fi
      found=""
      echo "swift.exe not visible yet attempt=$attempt"
      sleep 1
    done
  fi
  if [[ -z "$found" ]]; then
    found=$(first_find "/c/Users" -type f -path '*/Programs/Swift/Toolchains/*/usr/bin/swift.exe')
  fi
  echo "found_swift=${found:-}"
  if [[ -z "$found" ]]; then
    echo "swift.exe missing after installer" >&2
    exit 1
  fi
  found=$(to_unix "$found")
  local bindir
  bindir=$(dirname "$found")
  echo "bindir=$bindir"
  if [[ ! -f "$bindir/swift.exe" ]]; then
    echo "swift.exe missing in $bindir" >&2
    exit 1
  fi
  add_path "$bindir"
  local runtime=""
  local runtime_dll=""
  if [[ -n "$appdata" ]]; then
    runtime_dll="$appdata/Programs/Swift/Runtimes/${VERSION}/usr/bin/swiftCore.dll"
    if [[ -f "$runtime_dll" ]]; then
      runtime=$(dirname "$runtime_dll")
    elif [[ -d "$appdata/Programs/Swift/Runtimes" ]]; then
      runtime_dll=$(first_find "$appdata/Programs/Swift/Runtimes" -type f -name 'swiftCore.dll')
      if [[ -n "$runtime_dll" ]]; then
        runtime=$(dirname "$(to_unix "$runtime_dll")")
      fi
    fi
  fi
  if [[ -n "$runtime" ]]; then
    echo "runtime=$runtime"
    add_path "$runtime"
  fi
  local sdkroot=""
  if [[ -n "$appdata" ]]; then
    sdkroot="$appdata/Programs/Swift/Platforms/${VERSION}/Windows.platform/Developer/SDKs/Windows.sdk"
    if [[ ! -d "$sdkroot" ]]; then
      sdkroot=""
      if [[ -d "$appdata/Programs/Swift/Platforms" ]]; then
        ls -la "$appdata/Programs/Swift/Platforms" || true
        sdkroot=$(first_find "$appdata/Programs/Swift/Platforms" -type d -name 'Windows.sdk')
      fi
    fi
  fi
  echo "sdkroot=${sdkroot:-}"
  if [[ -z "$sdkroot" || ! -d "$sdkroot" ]]; then
    echo "Windows.sdk missing after installer" >&2
    exit 1
  fi
  if command -v cygpath >/dev/null 2>&1; then
    SDKROOT=$(cygpath -w "$sdkroot")
  else
    SDKROOT=$sdkroot
  fi
  export SDKROOT
  echo "SDKROOT=$SDKROOT"
  if [[ -n "${GITHUB_ENV:-}" ]]; then
    echo "SDKROOT=$SDKROOT" >> "$GITHUB_ENV"
  fi
  echo "PATH=$PATH"
  command -v swift
  command -v swift.exe || true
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
