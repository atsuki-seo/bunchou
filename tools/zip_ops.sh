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
