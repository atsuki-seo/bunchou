#!/usr/bin/env python3
"""Record PlantUML SVG geometry for UML coverage rows. Spec remains normative."""
from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
JAVA = ROOT / ".scratch" / "refimpl" / "jre" / "bin" / "java"
PLANTUML = ROOT / ".scratch" / "refimpl" / "plantuml.jar"
PROOF = ROOT / "output" / "verify-proof" / "claim-oracles" / "uml" / "plantuml"


def manuscript_body(path: Path) -> str:
    text = path.read_text(encoding="utf-8")
    match = re.search(r"```bunchou-figure\n(?:.*\n)*?uml:\n(.*?)caption:", text, re.S)
    if not match:
        return ""
    return match.group(1).strip()


def to_plantuml(body: str) -> str | None:
    lines = [line.rstrip() for line in body.splitlines() if line.strip()]
    if not lines:
        return None
    kind = lines[0].strip()
    rest = lines[1:]
    mapped: list[str] = []
    current_signal = "Clock"
    for line in rest:
        line = re.sub(r"usecase\s+\(([^)]+)\)", r"usecase \1", line)
        line = re.sub(r"^«([^»]+)»\s+class\s+", r"class ", line)
        if kind in {"activity"}:
            if line.strip() == "start":
                mapped.append("start")
                continue
            action = re.match(r"action\s+(\S+)", line.strip())
            if action:
                mapped.append(f":{action.group(1)};")
                continue
            decision = re.match(r"decision\s+(\S+)", line.strip())
            if decision:
                mapped.append(f"if ({decision.group(1)}) then (yes)")
                mapped.append("endif")
                continue
            line = line.replace("-->", "->")
        if kind in {"state"}:
            if re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*", line.strip()):
                mapped.append(f"state {line.strip()}")
                continue
        if kind in {"timing"}:
            sig = re.match(r"signal\s+(\S+)", line.strip())
            if sig:
                current_signal = sig.group(1)
                mapped.append(f'robust "{current_signal}" as {current_signal}')
                continue
            tick = re.match(r"(\d+):\s+(\S+)", line.strip())
            if tick:
                mapped.append(f"{current_signal} is {tick.group(2)}")
                continue
        mapped.append(line)
    if kind not in {
        "class",
        "object",
        "package",
        "component",
        "composite",
        "deployment",
        "profile",
        "usecase",
        "sequence",
        "communication",
        "activity",
        "state",
        "interaction",
        "timing",
    }:
        return None
    return "@startuml\n" + "\n".join(mapped) + "\n@enduml\n"


def observe_svg(svg: Path) -> dict:
    text = svg.read_text(encoding="utf-8") if svg.is_file() else ""
    width = height = None
    wmatch = re.search(r'\bwidth="([^"]+)"', text)
    hmatch = re.search(r'\bheight="([^"]+)"', text)
    if wmatch:
        width = wmatch.group(1)
    if hmatch:
        height = hmatch.group(1)
    return {
        "svg": str(svg) if svg.is_file() else None,
        "width": width,
        "height": height,
        "polygon_none": len(re.findall(r'<polygon[^>]*fill="none"', text)),
        "polygon_filled": len(re.findall(r"<polygon(?![^>]*fill=\"none\")", text)),
        "ellipse": text.count("<ellipse"),
        "line": text.count("<line"),
        "text_nodes": len(re.findall(r"<text[^>]*>", text)),
    }


def run_row(item: dict) -> dict:
    rec = {"id": item["id"], "status": "unobserved"}
    if item.get("status") == "意図的スキップ" or item["id"].startswith("UM-N") or item["id"] == "UM-L01":
        rec["status"] = "skipped"
        return rec
    manuscript = ROOT / item["manuscript"]
    body = manuscript_body(manuscript)
    src = to_plantuml(body)
    if src is None:
        rec["reason"] = "no PlantUML mapping"
        return rec
    if not JAVA.is_file() or not PLANTUML.is_file():
        rec["reason"] = "PlantUML observer is not installed"
        return rec
    PROOF.mkdir(parents=True, exist_ok=True)
    puml = PROOF / f"{item['id']}.puml"
    puml.write_text(src, encoding="utf-8")
    proc = subprocess.run(
        [str(JAVA), "-jar", str(PLANTUML), "-Playout=smetana", "-tsvg", "-o", str(PROOF), str(puml)],
        capture_output=True,
        text=True,
    )
    rec["exit"] = proc.returncode
    rec["stderr"] = proc.stderr.strip()[-300:]
    svg = PROOF / f"{item['id']}.svg"
    rec.update(observe_svg(svg))
    rec["status"] = "recorded" if proc.returncode == 0 and svg.is_file() else "failed"
    rec["plantuml"] = src
    return rec


def main() -> int:
    matrix = json.loads((ROOT / "docs" / "uml-coverage-matrix.json").read_text(encoding="utf-8"))
    rows = [run_row(item) for item in matrix["items"]]
    out = PROOF / "derived.json"
    PROOF.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"rows": rows}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    recorded = sum(1 for row in rows if row["status"] == "recorded")
    failed = sum(1 for row in rows if row["status"] == "failed")
    print(f"PlantUML recorded={recorded} failed={failed} total={len(rows)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
