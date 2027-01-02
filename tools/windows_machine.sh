#!/usr/bin/env bash
# Print x86_64 or aarch64 for the current Windows machine.
# Git Bash on windows-11-arm can report x86_64, so PROCESSOR_ARCHITECTURE wins.
set -euo pipefail

arch=$(uname -m)
case "${PROCESSOR_ARCHITECTURE:-}${PROCESSOR_ARCHITEW6432:-}" in
  *ARM64*|*arm64*) arch=aarch64 ;;
esac
case "$arch" in
  arm64) arch=aarch64 ;;
esac
printf '%s\n' "$arch"
