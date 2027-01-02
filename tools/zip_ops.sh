# Extract or write a zip archive with Info-ZIP or Windows PowerShell.

extract_zip() {
  local archive=$1 dest=$2
  mkdir -p "$dest"
  if command -v unzip >/dev/null 2>&1; then
    unzip -q "$archive" -d "$dest"
    return 0
  fi
  windows_zip extract "$archive" "$dest"
}

create_zip() {
  local zipfile=$1 name=$2
  rm -f "$zipfile"
  local py=""
  if command -v python3 >/dev/null 2>&1; then
    py=python3
  elif command -v python >/dev/null 2>&1; then
    py=python
  fi
  # Why not Compress-Archive: it writes backslash entry names, and Expand-Archive
  # then leaves bunchou.exe outside the unpacked directory.
  if [[ -n "$py" ]]; then
    "$py" - "$zipfile" "$name" <<'PY'
import os
import sys
import zipfile

archive, name = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED) as zf:
    for root, dirs, files in os.walk(name):
        dirs.sort()
        files.sort()
        rel_root = root.replace("\\", "/")
        if rel_root != name.replace("\\", "/"):
            zf.write(root, rel_root + "/")
        for filename in files:
            path = os.path.join(root, filename)
            zf.write(path, path.replace("\\", "/"))
PY
    return 0
  fi
  if command -v zip >/dev/null 2>&1; then
    zip -qr "$zipfile" "$name"
    return 0
  fi
  windows_zip create "$zipfile" "$name"
}

windows_zip() {
  local op=$1 left=$2 right=$3
  case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*|Windows_NT) ;;
    *)
      echo "zip tool missing for $op" >&2
      exit 1
      ;;
  esac
  local ps=powershell.exe
  if ! command -v powershell.exe >/dev/null 2>&1; then
    ps=powershell
  fi
  if ! command -v "$ps" >/dev/null 2>&1; then
    echo "powershell not found" >&2
    exit 1
  fi
  local left_win right_win
  left_win=$(cygpath -aw "$left")
  right_win=$(cygpath -aw "$right")
  if [[ "$op" == extract ]]; then
    MSYS2_ARG_CONV_EXCL='*' "$ps" -NoProfile -NonInteractive -Command \
      "Expand-Archive -LiteralPath '$left_win' -DestinationPath '$right_win' -Force"
  else
    MSYS2_ARG_CONV_EXCL='*' "$ps" -NoProfile -NonInteractive -Command \
      "Compress-Archive -LiteralPath '$right_win' -DestinationPath '$left_win' -Force"
  fi
}
