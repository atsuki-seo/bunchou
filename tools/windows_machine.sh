#!/usr/bin/env bash
# Print x86_64 or aarch64 for the current Windows machine.
# Git Bash on windows-11-arm can be the x64 build, so ask cmd.exe and RUNNER_ARCH.
set -euo pipefail

arch=x86_64
if [[ "${RUNNER_ARCH:-}" == ARM64 ]]; then
  arch=aarch64
elif command -v cmd.exe >/dev/null 2>&1; then
  pa=$(cmd.exe /c 'echo %PROCESSOR_ARCHITECTURE%' | tr -d '\r')
  case "$pa" in
    ARM64|arm64) arch=aarch64 ;;
  esac
else
  case "${PROCESSOR_ARCHITECTURE:-}${PROCESSOR_ARCHITEW6432:-}" in
    *ARM64*|*arm64*) arch=aarch64 ;;
  esac
  case "$(uname -m)" in
    aarch64|arm64) arch=aarch64 ;;
  esac
fi
printf '%s\n' "$arch"
