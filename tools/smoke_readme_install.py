#!/usr/bin/env python3
"""Run the README install, PATH, and typeset commands for this host."""
from __future__ import annotations

import argparse
import hashlib
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
README = ROOT / "README.md"
RELEASE_URL = re.compile(
    r"https://github\.com/atsuki-seo/bunchou/releases/download/v[^/\s]+/([^\s\\]+)"
)

HOSTS = {
    ("linux", "x86_64"): {
        "heading": "Linux x86_64",
        "archive": "bunchou-linux-x86_64.tar.gz",
        "unpack": "bunchou-linux-x86_64",
        "shell": "bash",
        "path_marker": "On Linux and macOS:",
        "typeset_lang": "bash",
    },
    ("linux", "aarch64"): {
        "heading": "Linux aarch64",
        "archive": "bunchou-linux-aarch64.tar.gz",
        "unpack": "bunchou-linux-aarch64",
        "shell": "bash",
        "path_marker": "On Linux and macOS:",
        "typeset_lang": "bash",
    },
    ("darwin", "arm64"): {
        "heading": "macOS arm64",
        "archive": "bunchou-macos-arm64.tar.gz",
        "unpack": "bunchou-macos-arm64",
        "shell": "bash",
        "path_marker": "On Linux and macOS:",
        "typeset_lang": "bash",
    },
    ("windows", "x86_64"): {
        "heading": "Windows x86_64",
        "archive": "bunchou-windows-x86_64.zip",
        "unpack": "bunchou-windows-x86_64",
        "shell": "powershell",
        "path_marker": "On Windows:",
        "typeset_lang": "powershell",
    },
    ("windows", "aarch64"): {
        "heading": "Windows aarch64",
        "archive": "bunchou-windows-aarch64.zip",
        "unpack": "bunchou-windows-aarch64",
        "shell": "powershell",
        "path_marker": "On Windows:",
        "typeset_lang": "powershell",
    },
}


def fail(message: str) -> None:
    print(f"smoke_readme_install: {message}", file=sys.stderr)
    raise SystemExit(1)


def detect_host() -> tuple[str, str]:
    system = platform.system().lower()
    machine = platform.machine().lower()
    if system == "windows":
        runner = os.environ.get("RUNNER_ARCH", "")
        proc = os.environ.get("PROCESSOR_ARCHITECTURE", "")
        if runner.upper() == "ARM64" or proc.upper() == "ARM64" or machine in {"arm64", "aarch64"}:
            return ("windows", "aarch64")
        return ("windows", "x86_64")
    if system == "darwin":
        if machine in {"arm64", "aarch64"}:
            return ("darwin", "arm64")
        fail(f"unsupported macOS machine {machine}")
    if system == "linux":
        if machine in {"x86_64", "amd64"}:
            return ("linux", "x86_64")
        if machine in {"aarch64", "arm64"}:
            return ("linux", "aarch64")
        fail(f"unsupported Linux machine {machine}")
    fail(f"unsupported host {system} {machine}")
    raise AssertionError("unreachable")


def section_between(text: str, start: str, end: str | None) -> str:
    start_at = text.find(start)
    if start_at < 0:
        fail(f"README is missing {start}")
    body = text[start_at + len(start) :]
    if end is None:
        return body
    end_at = body.find(end)
    if end_at < 0:
        fail(f"README is missing {end}")
    return body[:end_at]


def first_fence(text: str, lang: str) -> str:
    match = re.search(rf"```{lang}\n(.*?)```", text, re.S)
    if not match:
        fail(f"README is missing a ```{lang} block")
    return match.group(1).rstrip() + "\n"


def fence_after(text: str, marker: str, lang: str) -> str:
    at = text.find(marker)
    if at < 0:
        fail(f"README is missing {marker}")
    return first_fence(text[at + len(marker) :], lang)


def heading_fence(install: str, heading: str, lang: str) -> str:
    marker = f"### {heading}"
    at = install.find(marker)
    if at < 0:
        fail(f"README is missing {marker}")
    rest = install[at + len(marker) :]
    next_heading = re.search(r"\n### |\n## ", rest)
    chunk = rest if next_heading is None else rest[: next_heading.start()]
    return first_fence(chunk, lang)


def file_url(path: Path) -> str:
    resolved = path.resolve()
    as_posix = resolved.as_posix()
    if re.match(r"^[A-Za-z]:/", as_posix):
        return "file:///" + as_posix
    return resolved.as_uri()


def rewrite_downloads(script: str, workdir: Path) -> str:
    def replace(match: re.Match[str]) -> str:
        name = match.group(1)
        local = workdir / "standin" / name
        if not local.is_file():
            fail(f"local download stand-in missing: {name}")
        return file_url(local)

    rewritten = RELEASE_URL.sub(replace, script)
    if "https://github.com/atsuki-seo/bunchou/releases/download/" in rewritten:
        fail("README download URL was not rewritten to the packed archive")
    return rewritten


def write_sha256sums(workdir: Path, archive_name: str) -> None:
    digest = hashlib.sha256((workdir / archive_name).read_bytes()).hexdigest()
    (workdir / "SHA256SUMS").write_text(f"{digest}  {archive_name}\n", encoding="utf-8")


def powershell_exe() -> str:
    for name in ("pwsh", "powershell.exe", "powershell"):
        found = shutil.which(name)
        if found:
            return found
    fail("PowerShell is required to run the Windows README commands")
    raise AssertionError("unreachable")


def run_script(shell: str, script: str, workdir: Path) -> None:
    if shell == "bash":
        path = workdir / "readme-install.sh"
        path.write_text("#!/usr/bin/env bash\nset -euo pipefail\n" + script, encoding="utf-8")
        proc = subprocess.run(["bash", str(path)], cwd=workdir)
    else:
        path = workdir / "readme-install.ps1"
        path.write_text(
            "$ErrorActionPreference = 'Stop'\n"
            f"Set-Location -LiteralPath '{workdir}'\n"
            + script,
            encoding="utf-8",
        )
        proc = subprocess.run(
            [powershell_exe(), "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(path)],
            cwd=workdir,
        )
    if proc.returncode != 0:
        listing = sorted(p.relative_to(workdir).as_posix() for p in workdir.rglob("*"))
        print("smoke_readme_install: workdir listing:", flush=True)
        for item in listing[:80]:
            print(f"  {item}", flush=True)
        fail(f"README commands exited {proc.returncode}")


def check_pdf(pdf: Path) -> None:
    if not pdf.is_file() or pdf.stat().st_size == 0:
        fail(f"README typeset wrote no PDF: {pdf}")
    data = pdf.read_bytes()
    for needle, label in (
        (b"%PDF", "PDF header"),
        (b"/Type /Page", "page object"),
        (b"/FontFile", "embedded fonts"),
        (b"CMR10", "decay.pdf figure font"),
    ):
        if needle not in data:
            fail(f"README PDF is missing {label}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("archive", type=Path)
    args = parser.parse_args()
    archive = args.archive.resolve()
    if not archive.is_file():
        fail(f"missing archive {archive}")

    host = detect_host()
    spec = HOSTS.get(host)
    if spec is None:
        fail(f"no README host mapping for {host}")

    readme = README.read_text(encoding="utf-8")
    install = section_between(readme, "## Install", "## Release archive")
    release = section_between(readme, "## Release archive", "## Fonts")
    lang = "powershell" if spec["shell"] == "powershell" else "bash"
    install_block = heading_fence(install, spec["heading"], lang)
    path_block = fence_after(install, spec["path_marker"], lang)
    typeset_block = first_fence(release, spec["typeset_lang"])

    with tempfile.TemporaryDirectory(prefix="bunchou-readme-") as tmp:
        workdir = Path(tmp)
        standin = workdir / "standin"
        standin.mkdir()
        packed = standin / spec["archive"]
        shutil.copy2(archive, packed)
        write_sha256sums(standin, spec["archive"])
        script = rewrite_downloads(
            install_block + "\n" + path_block + "\n" + typeset_block,
            workdir,
        )
        print(f"running README commands for {spec['heading']}", flush=True)
        print(script, flush=True)
        run_script(spec["shell"], script, workdir)
        pdf = workdir / spec["unpack"] / "output" / "coverage-journal-tight.pdf"
        check_pdf(pdf)
        print(f"smoke_readme_install: PASS {spec['heading']}", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
