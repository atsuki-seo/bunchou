---
name: smoke-release
description: Unpack a Bunchou release archive and run the README typeset command. Use after archive, link, bundle, pack, or release-smoke workflow changes. Do not use for layout or paper changes. On Linux, do not treat a local run as macOS or Windows proof.
---

# Smoke a Bunchou release archive

This skill runs the same check as the GitHub matrix smoke job.

Layout, math, ruby, figure, and paper changes use [verify-bunchou](../verify-bunchou/SKILL.md). `paper_gate` stays the heavy developer gate. Do not put those gates on the release-smoke matrix.

## Who runs which OS

A Linux agent may pack and smoke the Linux archive on this machine.

macOS and Windows proof is the GitHub-hosted runner matrix log and the workflow artifact. Do not mark those OS rows complete from a Linux host, Wine, or WSL.

## Local Linux run

From the repository root:

```bash
tools/build_linux_release.sh
tools/pack_release.sh .scratch/bunchou-linux-static
tools/inspect_packed_binary.sh output/release/bunchou-linux-x86_64/bunchou
tools/smoke_release_isolated.sh output/release/bunchou-linux-x86_64.tar.gz
tools/smoke_readme_install.sh output/release/bunchou-linux-x86_64.tar.gz
```

Isolated smoke also runs `tools/smoke_release_relocatable.sh` and `tools/measure_launch_links.sh`. After that, run `tools/smoke_readme_install.sh` on the same archive. Relocatable smoke requires the README command in the unpack directory, PATH launch of the real binary from another cwd, and the same launch after the prefix moves. `tools/smoke_readme_install.sh` runs the README install, checksum, `PATH`, and typeset commands for the current host: bash and `sha256sum` on Linux, bash and `shasum` on macOS, PowerShell and `Get-FileHash` on Windows. Link measurement records symlink and wrapper launch. A failed symlink is an observation. Do not treat it as a smoke failure.

`tools/smoke_release.sh` unpacks the archive and runs:

```bash
./bunchou examples/coverage-journal-tight.bch --style-path examples/styles -o output/coverage-journal-tight.pdf
```

It exits 0 only when the PDF exists, contains a page object, embeds fonts, and still carries the `decay.pdf` figure font `CMR10`.

## macOS and Windows evidence

1. Confirm `.github/workflows/release-smoke.yml` is on the default branch. `workflow_dispatch` cannot start from the Actions UI until that file is on `main`. After the workflow has run once, `gh workflow run` can target another branch.
2. Start a run if one is not already going:

```bash
gh workflow run release-smoke.yml
gh run watch
```

3. Read the matrix job logs. Packed macOS output must show `otool -L` with no `/opt/homebrew` or `/usr/local`, `codesign --verify --strict`, isolated smoke exit 0, and `smoke_readme_install: PASS macOS arm64`. Packed Windows output must show dependents that sit beside `bunchou.exe`, isolated smoke exit 0 with vcpkg hidden, and `smoke_readme_install: PASS Windows x86_64` or `PASS Windows aarch64`. Linux aarch64 uses `ubuntu-24.04-arm`. Windows ARM uses `windows-11-arm`. Do not treat either arch as official until pack, smoke, and the README commands pass on that runner.
4. Download the `bunchou-macos`, `bunchou-windows`, `bunchou-windows-arm64`, `bunchou-linux`, and `bunchou-linux-aarch64` artifacts. Keep the inspect text, relocatable output, launch-links observations, and the archive.

If the workflow file is not on `main`, record macOS and Windows as INCONCLUSIVE.

## Tag publish

A `v*` tag always runs the smoke matrix. After every matrix job succeeds, the `publish` job collects the five archives, writes `SHA256SUMS`, creates or refreshes the GitHub Release, and pins README, Homebrew, and WinGet metadata to those hashes. Do not upload a tag release by hand unless that publish job failed. Do not treat a skipped smoke matrix as a published release.
