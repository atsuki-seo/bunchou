#!/usr/bin/env python3
"""Deterministic v1 flat .txt → Design Alpha .bch (see docs/authoring-redesign/migration.md)."""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OMIT_KEYS = frozenset(
    {"paper", "columns", "margin-top", "margin-bottom", "margin-left", "margin-right", "column-gap"}
)
FENCE_MAP = {
    "figure": "bunchou-figure",
    "table": "bunchou-table",
    "theorem": "bunchou-theorem",
    "lemma": "bunchou-lemma",
    "definition": "bunchou-definition",
    "proof": "bunchou-proof",
    "listing": "bunchou-listing",
    "algorithm": "bunchou-algorithm",
    "align": "bunchou-align",
}
MARK_RE = re.compile(r"^(?P<name>.*?)(?P<mark>[†‡*]+)$")


def key_value(line: str) -> tuple[str, str] | None:
    t = line.strip()
    if not t or ":" not in t:
        return None
    key, _, value = t.partition(":")
    key = key.strip()
    if not key or " " in key:
        return None
    return key, value.strip()


def body_starts(line: str) -> bool:
    t = line.strip()
    if not t:
        return False
    if key_value(line) is not None:
        return False
    if t.startswith(("#", "$$", ":::", "|", "= ")):
        return True
    return True


def split_preamble_body(lines: list[str]) -> tuple[list[str], list[str]]:
    i = 0
    preamble: list[str] = []
    while i < len(lines):
        t = lines[i].strip()
        if not t:
            i += 1
            continue
        if key_value(lines[i]) is not None:
            preamble.append(lines[i])
            i += 1
            continue
        break
    return preamble, lines[i:]


def parse_mark_name(value: str) -> tuple[str, str]:
    m = MARK_RE.match(value.strip())
    if not m:
        return value.strip(), ""
    return m.group("name").strip(), m.group("mark")


def yaml_quote(s: str) -> str:
    if not s:
        return '""'
    if any(c in s for c in ':"\'\n#'):
        esc = s.replace("\\", "\\\\").replace('"', '\\"')
        return f'"{esc}"'
    return s


def emit_yaml(preamble: list[str]) -> str:
    kv: dict[str, list[str]] = {}
    for line in preamble:
        if not line.strip():
            continue
        k, v = key_value(line) or ("", "")
        if not k:
            continue
        kv.setdefault(k, []).append(v)

    if "style" in kv and "profile" not in kv:
        kv["profile"] = kv.pop("style")

    authors_raw = kv.pop("author", [])
    affiliations_raw = kv.pop("affiliation", [])
    authors: list[tuple[str, str]] = [parse_mark_name(a) for a in authors_raw]
    affils: list[tuple[str, str, str]] = []
    for idx, a in enumerate(affiliations_raw, start=1):
        name, mark = parse_mark_name(a)
        affils.append((f"aff-{idx}", name, mark))

    def aff_id_for_mark(mark: str) -> str | None:
        for aid, _n, m in affils:
            if mark and m == mark:
                return aid
        return None

    author_en_lines = kv.pop("author-en", [])

    out: list[str] = ["---"]
    for k in sorted(kv.keys()):
        if k in OMIT_KEYS or k in ("author", "affiliation", "style"):
            continue
        for v in kv[k]:
            if k in ("keywords", "keywords-en") and "," in v:
                parts = [p.strip() for p in re.split(r"[,，]", v) if p.strip()]
                out.append(f"{k}: [{', '.join(yaml_quote(p) for p in parts)}]")
            else:
                out.append(f"{k}: {yaml_quote(v)}")

    if authors:
        out.append("authors:")
        for name, mark in authors:
            out.append(f"  - name: {yaml_quote(name)}")
            if mark:
                out.append(f"    mark: {yaml_quote(mark)}")
                ref = aff_id_for_mark(mark)
                if ref:
                    out.append(f"    affiliation-ref: {ref}")
    if affils:
        out.append("affiliations:")
        for aid, name, mark in affils:
            out.append(f"  - id: {aid}")
            out.append(f"    name: {yaml_quote(name)}")
            if mark:
                out.append(f"    mark: {yaml_quote(mark)}")

    if author_en_lines:
        out.append("author-en:")
        for line in author_en_lines:
            line = line.strip()
            mark = ""
            if line and line[0] in "†‡*":
                mark = line[0]
                text = line[1:].strip()
            else:
                text = line
            out.append(f"  - text: {yaml_quote(text)}")
            if mark:
                out.append(f"    mark: {yaml_quote(mark)}")

    out.append("---")
    return "\n".join(out)


def transform_heading(line: str) -> str:
    t = line.strip()
    if t.startswith("## "):
        title = t[3:]
        if title in ("謝辞", "参考文献", "付録"):
            return f"== {title}"
        return f"== {title}"
    if t.startswith("# "):
        return f"= {t[2:]}"
    return line


def transform_body(lines: list[str], wrap_root_table: bool = False) -> list[str]:
    out: list[str] = []
    i = 0
    while i < len(lines):
        raw = lines[i]
        t = raw.strip()
        if t.startswith("$$"):
            label = None
            first = t[2:].strip()
            buf: list[str] = []
            if "$$" in first:
                part, rest = first.split("$$", 1)
                buf.append(part)
                label = parse_label(rest)
                out.append(f"```math{(' label=' + label) if label else ''}")
                out.append(buf[0].strip())
                out.append("```")
                i += 1
                continue
            buf.append(first)
            i += 1
            while i < len(lines):
                lt = lines[i]
                if "$$" in lt:
                    before, after = lt.split("$$", 1)
                    buf.append(before)
                    label = parse_label(after)
                    out.append(f"```math{(' label=' + label) if label else ''}")
                    out.extend(buf)
                    out.append("```")
                    i += 1
                    break
                buf.append(lt)
                i += 1
            continue
        if t.startswith(":::"):
            kind = t[3:].strip()
            mapped = FENCE_MAP.get(kind, f"bunchou-{kind}")
            i += 1
            body: list[str] = []
            while i < len(lines) and lines[i].strip() != ":::":
                body.append(lines[i])
                i += 1
            if i < len(lines):
                i += 1
            info = mapped
            if kind == "theorem" and body and body[0].strip().startswith("id:"):
                id_line = body[0].strip()
                body = body[1:]
                id_val = id_line.split(":", 1)[1].strip()
                info = f"{mapped} id={id_val}"
            out.append(f"```{info}")
            out.extend(body)
            out.append("```")
            continue
        if wrap_root_table and t.startswith("|"):
            rows: list[str] = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                rows.append(lines[i])
                i += 1
            out.append("```bunchou-table")
            out.extend(rows)
            out.append("```")
            continue
        if t.startswith("#"):
            out.append(transform_heading(raw))
            i += 1
            continue
        out.append(raw)
        i += 1
    return out


def parse_label(rest: str) -> str | None:
    m = re.search(r"\{#([^}]+)\}", rest.strip())
    return m.group(1) if m else None


def migrate_text(text: str, *, wrap_root_table: bool = False) -> str:
    lines = text.splitlines()
    preamble, body = split_preamble_body(lines)
    yaml = emit_yaml(preamble)
    body_out = transform_body(body, wrap_root_table=wrap_root_table)
    return yaml + "\n" + "\n".join(body_out) + ("\n" if text.endswith("\n") else "")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("paths", nargs="*", type=Path, help="v1 .txt files (default: examples gate list)")
    ap.add_argument("--check", action="store_true", help="compare migrated output to existing .bch")
    ap.add_argument("--write", action="store_true", help="write .bch next to each .txt")
    args = ap.parse_args()

    default_paths: list[Path] = []
    paths = [(p if p.is_absolute() else ROOT / p) for p in (args.paths or default_paths)]
    failed = 0
    for path in paths:
        if not path.is_file():
            print(f"skip missing {path}", file=sys.stderr)
            continue
        wrap = path.name == "case-c.txt"
        text = path.read_text(encoding="utf-8")
        migrated = migrate_text(text, wrap_root_table=wrap)
        out_path = path.with_suffix(".bch")
        if args.check and out_path.is_file():
            existing = out_path.read_text(encoding="utf-8")
            if existing != migrated:
                print(f"CHECK FAIL {path.name}", file=sys.stderr)
                failed += 1
            else:
                print(f"CHECK OK {path.name}")
        elif args.write:
            out_path.write_text(migrated, encoding="utf-8")
            rel = out_path.relative_to(ROOT) if ROOT in out_path.parents or out_path.parent == ROOT else out_path
            print(f"wrote {rel}")
        else:
            print(migrated[:200] + ("..." if len(migrated) > 200 else ""))
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())