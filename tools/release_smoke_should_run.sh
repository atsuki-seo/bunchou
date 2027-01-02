#!/usr/bin/env bash
# Print RUN or SKIP for a newline-separated list of changed paths.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
LIST=${1:-}
if [[ -z "$LIST" ]]; then
  echo "usage: tools/release_smoke_should_run.sh path/to/changed-files.txt" >&2
  exit 2
fi

match_one() {
  local path=$1
  case "$path" in
    Sources/*|Package.swift|Package.resolved) return 0 ;;
    tools/pack_release.sh|tools/smoke_release.sh|tools/smoke_release_isolated.sh) return 0 ;;
    tools/smoke_readme_install.sh|tools/smoke_readme_install.py) return 0 ;;
    tools/smoke_release_relocatable.sh|tools/measure_launch_links.sh) return 0 ;;
    README.md|tools/check_user_docs.sh) return 0 ;;
    tools/check_release_checksums.sh|packaging/*) return 0 ;;
    tools/collect_release_assets.sh|tools/publish_github_release.sh|tools/pin_release_metadata.sh) return 0 ;;
    tools/inspect_packed_binary.sh|tools/measure_closure.sh) return 0 ;;
    tools/bundle_macos_runtime.sh|tools/bundle_windows_runtime.sh) return 0 ;;
    tools/build_linux_release.sh|tools/build_linux_static_deps.sh) return 0 ;;
    tools/fetch_release_fonts.sh|tools/release_smoke_should_run.sh|tools/zip_ops.sh) return 0 ;;
    tools/install_release_swift.sh|tools/windows_msvc_env.sh|tools/probe_windows_swift.sh) return 0 ;;
    tools/install_windows_font_libs.sh|tools/build_windows_release.sh|tools/windows_machine.sh) return 0 ;;
    .github/workflows/release-smoke.yml) return 0 ;;
    examples/first-manuscript.bch|examples/coverage-journal-tight.bch|examples/styles/*|examples/figures/decay.pdf) return 0 ;;
    NOTICE|LICENSE|licenses/*|fonts/LICENSE-OFL.txt) return 0 ;;
  esac
  return 1
}

while IFS= read -r path || [[ -n "$path" ]]; do
  [[ -n "$path" ]] || continue
  if match_one "$path"; then
    echo "RUN $path"
    exit 0
  fi
done < "$LIST"

echo "SKIP"
exit 0
