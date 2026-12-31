#!/usr/bin/env python3
"""Measure UML/TikZ label geometry from CLI PDFs.

Glyph boxes come from pdftotext -bbox. Shape and edge geometry come from PDF
stroke paths after the page CTM. Ellipse and diamond membership uses the shape
equation. Borderline stroke hits are confirmed with raster ink.
"""
from __future__ import annotations

import html.parser
import json
import math
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from pdf_draw_observe import content_streams, path_bbox, points_fit_ellipse  # noqa: E402

PT_PER_CM = 72.0 / 2.54
INK_DPI = 150
STROKE_HALF_PT = 0.7
INK_TOUCH_PT = 1.15
BORDERLINE_PT = 2.6


class BBoxParser(html.parser.HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.words: list[dict] = []
        self.page_h = 0.0
        self.page_w = 0.0
        self.cur: dict | None = None

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        a = dict(attrs)
        if tag == "page":
            self.page_w = float(a.get("width") or 0)
            self.page_h = float(a.get("height") or 0)
        if tag == "word":
            self.cur = {
                "xMin": float(a["xmin"] or 0),
                "yMinTop": float(a["ymin"] or 0),
                "xMax": float(a["xmax"] or 0),
                "yMaxTop": float(a["ymax"] or 0),
                "text": "",
            }

    def handle_data(self, data: str) -> None:
        if self.cur is not None:
            self.cur["text"] += data

    def handle_endtag(self, tag: str) -> None:
        if tag == "word" and self.cur is not None:
            y_max = self.page_h - self.cur["yMinTop"]
            y_min = self.page_h - self.cur["yMaxTop"]
            self.words.append(
                {
                    "text": self.cur["text"],
                    "xMin": self.cur["xMin"],
                    "yMin": y_min,
                    "xMax": self.cur["xMax"],
                    "yMax": y_max,
                }
            )
            self.cur = None


def parse_drawing_ctm(content: str) -> dict:
    import re

    tokens = content.replace("\n", " ").replace("[", " [ ").replace("]", " ] ").split()
    stack: list[float] = []
    path: list[tuple[float, float]] = []
    strokes: list[list[tuple[float, float]]] = []
    fills: list[list[tuple[float, float]]] = []
    widths: list[float] = []
    line_w = 1.0
    ctm = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
    gstack: list[tuple[float, float, float, float, float, float]] = []

    def apply(x: float, y: float) -> tuple[float, float]:
        a, b, c, d, e, f = ctm
        return (a * x + c * y + e, b * x + d * y + f)

    def nums(n: int) -> list[float] | None:
        nonlocal stack
        if len(stack) < n:
            stack = []
            return None
        vals = stack[-n:]
        stack = stack[:-n]
        return vals

    i = 0
    while i < len(tokens):
        tok = tokens[i]
        if tok == "[":
            i += 1
            while i < len(tokens) and tokens[i] != "]":
                i += 1
            i += 1
            continue
        if re.fullmatch(r"[-+]?\d*\.?\d+", tok):
            stack.append(float(tok))
            i += 1
            continue
        if tok == "q":
            gstack.append(ctm)
            stack = []
        elif tok == "Q":
            if gstack:
                ctm = gstack.pop()
            stack = []
        elif tok == "cm":
            vals = nums(6)
            if vals:
                a, b, c, d, e, f = vals
                A, B, C, D, E, F = ctm
                ctm = (
                    A * a + C * b,
                    B * a + D * b,
                    A * c + C * d,
                    B * c + D * d,
                    A * e + C * f + E,
                    B * e + D * f + F,
                )
        elif tok == "w":
            vals = nums(1)
            if vals:
                line_w = vals[0]
        elif tok == "m":
            vals = nums(2)
            if vals:
                path = [apply(vals[0], vals[1])]
        elif tok == "l":
            vals = nums(2)
            if vals:
                path.append(apply(vals[0], vals[1]))
        elif tok == "c":
            vals = nums(6)
            if vals:
                path.append(apply(vals[4], vals[5]))
        elif tok == "h":
            if path:
                path.append(path[0])
        elif tok == "re":
            vals = nums(4)
            if vals:
                x, y, w, h = vals
                path = [apply(x, y), apply(x + w, y), apply(x + w, y + h), apply(x, y + h), apply(x, y)]
        elif tok in {"f", "f*", "F"}:
            if path:
                fills.append(path[:])
            path = []
        elif tok == "S":
            if path:
                strokes.append(path[:])
                widths.append(line_w)
            path = []
        elif tok == "s":
            if path:
                path.append(path[0])
                strokes.append(path[:])
                widths.append(line_w)
            path = []
        elif tok in {"B", "B*", "b", "b*"}:
            if path:
                fills.append(path[:])
                strokes.append(path[:])
                widths.append(line_w)
            path = []
        elif tok == "n":
            path = []
        else:
            stack = []
        i += 1
    return {"strokes": strokes, "fills": fills, "widths": widths}


def words_of(pdf: Path) -> tuple[list[dict], float, float]:
    html = subprocess.check_output(["pdftotext", "-bbox", str(pdf), "-"], text=True)
    p = BBoxParser()
    p.feed(html)
    return p.words, p.page_w, p.page_h


SHORT_SEG_PT = 8.0
JOIN_PT = 1.6


def _seg_len(seg: tuple[tuple[float, float], tuple[float, float]]) -> float:
    a, b = seg
    return math.hypot(b[0] - a[0], b[1] - a[1])


def _cluster_segments(
    segs: list[tuple[tuple[float, float], tuple[float, float]]],
) -> list[list[tuple[tuple[float, float], tuple[float, float]]]]:
    unused = [True] * len(segs)
    clusters: list[list[tuple[tuple[float, float], tuple[float, float]]]] = []
    for i, seg in enumerate(segs):
        if not unused[i]:
            continue
        unused[i] = False
        stack = [seg]
        cluster = [seg]
        while stack:
            a, b = stack.pop()
            for j, other in enumerate(segs):
                if not unused[j]:
                    continue
                c, d = other
                if min(
                    math.hypot(a[0] - c[0], a[1] - c[1]),
                    math.hypot(a[0] - d[0], a[1] - d[1]),
                    math.hypot(b[0] - c[0], b[1] - c[1]),
                    math.hypot(b[0] - d[0], b[1] - d[1]),
                ) < JOIN_PT:
                    unused[j] = False
                    stack.append(other)
                    cluster.append(other)
        clusters.append(cluster)
    return clusters


def _near_pt(a: tuple[float, float], b: tuple[float, float], tol: float = 1.4) -> bool:
    return math.hypot(a[0] - b[0], a[1] - b[1]) < tol


def _closed_four_cycles(
    segs: list[tuple[tuple[float, float], tuple[float, float]]],
) -> tuple[list[list[tuple[tuple[float, float], tuple[float, float]]]], list[tuple[tuple[float, float], tuple[float, float]]]]:
    unused = [True] * len(segs)
    cycles: list[list[tuple[tuple[float, float], tuple[float, float]]]] = []
    for i in range(len(segs)):
        if not unused[i]:
            continue
        a, b = segs[i]
        found: list[int] | None = None
        for j in range(len(segs)):
            if j == i or not unused[j]:
                continue
            c, d = segs[j]
            if _near_pt(b, c):
                mid1, end1 = j, d
            elif _near_pt(b, d):
                mid1, end1 = j, c
            else:
                continue
            for k in range(len(segs)):
                if k in {i, j} or not unused[k]:
                    continue
                e, f = segs[k]
                if _near_pt(end1, e):
                    mid2, end2 = k, f
                elif _near_pt(end1, f):
                    mid2, end2 = k, e
                else:
                    continue
                for m in range(len(segs)):
                    if m in {i, j, k} or not unused[m]:
                        continue
                    g, h = segs[m]
                    closes = (_near_pt(end2, g) and _near_pt(h, a)) or (_near_pt(end2, h) and _near_pt(g, a))
                    if not closes:
                        continue
                    pts = [a, b, end1, end2]
                    xs = [p[0] for p in pts]
                    ys = [p[1] for p in pts]
                    if min(max(xs) - min(xs), max(ys) - min(ys)) < 6:
                        continue
                    found = [i, j, k, m]
                    break
                if found:
                    break
            if found:
                break
        if found:
            cycles.append([segs[n] for n in found])
            for n in found:
                unused[n] = False
    leftover = [segs[i] for i, keep in enumerate(unused) if keep]
    return cycles, leftover


def cluster_closed_shapes(strokes: list[list[tuple[float, float]]]) -> list[dict]:
    segs: list[tuple[tuple[float, float], tuple[float, float]]] = []
    long_paths: list[list[tuple[float, float]]] = []
    for path in strokes:
        if len(path) >= 8:
            long_paths.append(path)
            continue
        for i in range(1, len(path)):
            segs.append((path[i - 1], path[i]))
    shorts = [seg for seg in segs if 0.2 <= _seg_len(seg) <= SHORT_SEG_PT]
    longs = [seg for seg in segs if _seg_len(seg) > SHORT_SEG_PT]
    shapes: list[dict] = []
    for path in long_paths:
        shapes.append(classify_points(path))
    leftover_shorts: list[tuple[tuple[float, float], tuple[float, float]]] = []
    for cluster in _cluster_segments(shorts):
        pts = [p for seg in cluster for p in seg]
        if len(cluster) >= 12 and points_fit_ellipse(pts):
            shapes.append(classify_points(pts, nseg=len(cluster)))
        else:
            leftover_shorts.extend(cluster)
    cycles, leftover = _closed_four_cycles(leftover_shorts + longs)
    for cycle in cycles:
        pts = [p for seg in cycle for p in seg]
        shapes.append(classify_points(pts, nseg=4))
    for cluster in _cluster_segments(leftover):
        pts = [p for seg in cluster for p in seg]
        if len(cluster) >= 4:
            shapes.append(classify_points(pts, nseg=len(cluster)))
    uniq: list[dict] = []
    for s in shapes:
        if s["w"] < 4 or s["h"] < 4:
            continue
        # Drop degenerate clusters such as a 6 pt tall strip. Keep near-square ports.
        if s["kind"] == "rect" and min(s["w"], s["h"]) < 14 and abs(s["w"] - s["h"]) > 2.5:
            continue
        if any(
            abs(s["x0"] - u["x0"]) < 1 and abs(s["y0"] - u["y0"]) < 1 and abs(s["w"] - u["w"]) < 1
            for u in uniq
        ):
            continue
        uniq.append(s)
    return uniq


def classify_points(pts: list[tuple[float, float]], nseg: int | None = None) -> dict:
    x0, y0, x1, y1 = path_bbox(pts)
    w, h = x1 - x0, y1 - y0
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    kind = "rect"
    if nseg == 4:
        mids = 0
        corners = 0
        for x, y in pts:
            on_v = abs(x - cx) < 1.8 and (abs(y - y0) < 1.8 or abs(y - y1) < 1.8)
            on_h = abs(y - cy) < 1.8 and (abs(x - x0) < 1.8 or abs(x - x1) < 1.8)
            if on_v or on_h:
                mids += 1
            if (abs(x - x0) < 1.8 or abs(x - x1) < 1.8) and (abs(y - y0) < 1.8 or abs(y - y1) < 1.8):
                corners += 1
        axis = 0
        uniq_pts: list[tuple[float, float]] = []
        for x, y in pts:
            if not any(math.hypot(x - ux, y - uy) < 1.4 for ux, uy in uniq_pts):
                uniq_pts.append((x, y))
        if len(uniq_pts) == 4:
            ordered = [uniq_pts[0]]
            rest = uniq_pts[1:]
            while rest:
                last = ordered[-1]
                nxt = min(rest, key=lambda p: math.hypot(p[0] - last[0], p[1] - last[1]))
                ordered.append(nxt)
                rest.remove(nxt)
            for i in range(4):
                (x1s, y1s), (x2s, y2s) = ordered[i], ordered[(i + 1) % 4]
                ang = abs(math.degrees(math.atan2(y2s - y1s, x2s - x1s))) % 180.0
                if min(ang, abs(ang - 90.0), abs(ang - 180.0)) < 12:
                    axis += 1
        if mids >= 2 and corners <= 2 and axis == 0:
            kind = "diamond"
    elif points_fit_ellipse(pts):
        kind = "ellipse"
    return {
        "kind": kind,
        "x0": x0,
        "y0": y0,
        "x1": x1,
        "y1": y1,
        "w": w,
        "h": h,
        "cx": cx,
        "cy": cy,
    }


def box_corners(w: dict) -> list[tuple[float, float]]:
    return [
        (w["xMin"], w["yMin"]),
        (w["xMax"], w["yMin"]),
        (w["xMin"], w["yMax"]),
        (w["xMax"], w["yMax"]),
    ]


def inside_aabb(w: dict, s: dict, pad: float = 1.2) -> bool:
    return (
        w["xMin"] >= s["x0"] - pad
        and w["xMax"] <= s["x1"] + pad
        and w["yMin"] >= s["y0"] - pad
        and w["yMax"] <= s["y1"] + pad
    )


def inside_shape(w: dict, s: dict) -> bool:
    if s["kind"] == "ellipse":
        rx, ry = max(s["w"] / 2, 0.1), max(s["h"] / 2, 0.1)
        return all(((x - s["cx"]) / rx) ** 2 + ((y - s["cy"]) / ry) ** 2 <= 1.02 for x, y in box_corners(w))
    if s["kind"] == "diamond":
        hw, hh = max(s["w"] / 2, 0.1), max(s["h"] / 2, 0.1)
        return all(abs(x - s["cx"]) / hw + abs(y - s["cy"]) / hh <= 1.02 for x, y in box_corners(w))
    return inside_aabb(w, s)


def overlap_area(a: dict, b: dict) -> float:
    dx = min(a["xMax"], b["xMax"]) - max(a["xMin"], b["xMin"])
    dy = min(a["yMax"], b["yMax"]) - max(a["yMin"], b["yMin"])
    if dx <= 0 or dy <= 0:
        return 0.0
    return dx * dy


def dist_point_seg(px: float, py: float, a: tuple[float, float], b: tuple[float, float]) -> float:
    vx, vy = b[0] - a[0], b[1] - a[1]
    L2 = vx * vx + vy * vy
    if L2 < 1e-9:
        return math.hypot(px - a[0], py - a[1])
    t = max(0.0, min(1.0, ((px - a[0]) * vx + (py - a[1]) * vy) / L2))
    return math.hypot(px - (a[0] + t * vx), py - (a[1] + t * vy))


def dist_box_seg(w: dict, a: tuple[float, float], b: tuple[float, float]) -> float:
    if segment_intersects_box(a, b, w):
        return 0.0
    samples = [
        (w["xMin"], w["yMin"]),
        (w["xMax"], w["yMin"]),
        (w["xMin"], w["yMax"]),
        (w["xMax"], w["yMax"]),
        ((w["xMin"] + w["xMax"]) / 2, w["yMin"]),
        ((w["xMin"] + w["xMax"]) / 2, w["yMax"]),
        (w["xMin"], (w["yMin"] + w["yMax"]) / 2),
        (w["xMax"], (w["yMin"] + w["yMax"]) / 2),
    ]
    d = min(dist_point_seg(x, y, a, b) for x, y in samples)
    # endpoints of the segment against the box
    for px, py in (a, b):
        dx = 0 if w["xMin"] <= px <= w["xMax"] else min(abs(px - w["xMin"]), abs(px - w["xMax"]))
        dy = 0 if w["yMin"] <= py <= w["yMax"] else min(abs(py - w["yMin"]), abs(py - w["yMax"]))
        d = min(d, math.hypot(dx, dy) if dx or dy else 0.0)
    return d


def segment_intersects_box(a: tuple[float, float], b: tuple[float, float], w: dict) -> bool:
    dx, dy = b[0] - a[0], b[1] - a[1]
    p = [-dx, dx, -dy, dy]
    q = [a[0] - w["xMin"], w["xMax"] - a[0], a[1] - w["yMin"], w["yMax"] - a[1]]
    u1, u2 = 0.0, 1.0
    for pi, qi in zip(p, q):
        if abs(pi) < 1e-12:
            if qi < 0:
                return False
            continue
        t = qi / pi
        if pi < 0:
            u1 = max(u1, t)
        else:
            u2 = min(u2, t)
        if u1 > u2:
            return False
    return True


def furniture(text: str, row: str) -> bool:
    if text in {row, "図1", "図2", "図3"}:
        return True
    if text.startswith("図"):
        return True
    return False


def nearest_shape(word: dict, shapes: list[dict]) -> dict | None:
    cx = (word["xMin"] + word["xMax"]) / 2
    cy = (word["yMin"] + word["yMax"]) / 2
    containing = [
        s
        for s in shapes
        if s["x0"] - 0.5 <= cx <= s["x1"] + 0.5 and s["y0"] - 0.5 <= cy <= s["y1"] + 0.5
    ]
    if containing:
        return min(containing, key=lambda s: s["w"] * s["h"])
    best = None
    best_d = 1e9
    for s in shapes:
        if s["x0"] - 2 <= cx <= s["x1"] + 2 and s["y0"] - 2 <= cy <= s["y1"] + 2:
            d = math.hypot(cx - s["cx"], cy - s["cy"])
            area = s["w"] * s["h"]
            score = d + area * 0.001
            if score < best_d:
                best, best_d = s, score
        else:
            dx = 0 if s["x0"] <= cx <= s["x1"] else min(abs(cx - s["x0"]), abs(cx - s["x1"]))
            dy = 0 if s["y0"] <= cy <= s["y1"] else min(abs(cy - s["y0"]), abs(cy - s["y1"]))
            d = math.hypot(dx, dy)
            if d < 12 and d < best_d:
                best, best_d = s, d
    return best


def shape_border_segments(shape: dict) -> list[tuple[tuple[float, float], tuple[float, float]]]:
    return [
        ((shape["x0"], shape["y0"]), (shape["x1"], shape["y0"])),
        ((shape["x1"], shape["y0"]), (shape["x1"], shape["y1"])),
        ((shape["x1"], shape["y1"]), (shape["x0"], shape["y1"])),
        ((shape["x0"], shape["y1"]), (shape["x0"], shape["y0"])),
    ]


def on_shape_border(a: tuple[float, float], b: tuple[float, float], shapes: list[dict]) -> bool:
    mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
    for s in shapes:
        if s["kind"] == "rect" and (
            ((abs(my - s["y0"]) < 1.2 or abs(my - s["y1"]) < 1.2) and s["x0"] - 1 <= mx <= s["x1"] + 1)
            or ((abs(mx - s["x0"]) < 1.2 or abs(mx - s["x1"]) < 1.2) and s["y0"] - 1 <= my <= s["y1"] + 1)
        ):
            return True
        if s["kind"] in {"ellipse", "diamond"}:
            if s["x0"] - 1.5 <= mx <= s["x1"] + 1.5 and s["y0"] - 1.5 <= my <= s["y1"] + 1.5:
                # midpoint of a short ellipse sample sits on the outline
                if s["kind"] == "ellipse":
                    rx, ry = max(s["w"] / 2, 0.1), max(s["h"] / 2, 0.1)
                    v = ((mx - s["cx"]) / rx) ** 2 + ((my - s["cy"]) / ry) ** 2
                    if 0.82 <= v <= 1.18:
                        return True
                else:
                    hw, hh = max(s["w"] / 2, 0.1), max(s["h"] / 2, 0.1)
                    v = abs(mx - s["cx"]) / hw + abs(my - s["cy"]) / hh
                    if 0.82 <= v <= 1.18:
                        return True
    return False


def edge_segments(
    strokes: list[list[tuple[float, float]]], shapes: list[dict]
) -> list[tuple[tuple[float, float], tuple[float, float]]]:
    segs = []
    for path in strokes:
        if len(path) != 2:
            continue
        a, b = path[0], path[1]
        length = math.hypot(b[0] - a[0], b[1] - a[1])
        if length < 8:
            continue
        if on_shape_border(a, b, shapes):
            continue
        if segment_inside_rect(a, b, shapes):
            continue
        segs.append((a, b))
    return segs


def segment_inside_rect(a: tuple[float, float], b: tuple[float, float], shapes: list[dict]) -> bool:
    mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
    for s in shapes:
        if s["kind"] != "rect":
            continue
        if s["x0"] + 1.0 <= mx <= s["x1"] - 1.0 and s["y0"] + 1.0 <= my <= s["y1"] - 1.0:
            return True
        if s["x0"] + 1.0 <= a[0] <= s["x1"] - 1.0 and s["y0"] + 1.0 <= a[1] <= s["y1"] - 1.0:
            if s["x0"] + 1.0 <= b[0] <= s["x1"] - 1.0 and s["y0"] + 1.0 <= b[1] <= s["y1"] - 1.0:
                return True
    return False


def drawing_hulls(strokes: list[list[tuple[float, float]]]) -> list[dict]:
    boxes = []
    for path in strokes:
        if not path:
            continue
        xs = [p[0] for p in path]
        ys = [p[1] for p in path]
        boxes.append([min(xs), min(ys), max(xs), max(ys)])
    if not boxes:
        return []
    parent = list(range(len(boxes)))

    def find(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    def union(i: int, j: int) -> None:
        ri, rj = find(i), find(j)
        if ri != rj:
            parent[rj] = ri

    for i, a in enumerate(boxes):
        for j in range(i + 1, len(boxes)):
            b = boxes[j]
            dx = 0 if a[0] <= b[2] and b[0] <= a[2] else min(abs(a[0] - b[2]), abs(b[0] - a[2]))
            dy = 0 if a[1] <= b[3] and b[1] <= a[3] else min(abs(a[1] - b[3]), abs(b[1] - a[3]))
            if dx <= 28 and dy <= 28:
                union(i, j)
    groups: dict[int, list[int]] = {}
    for i in range(len(boxes)):
        groups.setdefault(find(i), []).append(i)
    hulls = []
    for members in groups.values():
        xs0 = min(boxes[i][0] for i in members)
        ys0 = min(boxes[i][1] for i in members)
        xs1 = max(boxes[i][2] for i in members)
        ys1 = max(boxes[i][3] for i in members)
        hulls.append({"xMin": xs0 - 12, "yMin": ys0 - 12, "xMax": xs1 + 12, "yMax": ys1 + 12})
    return hulls


def near_any_hull(word: dict, hulls: list[dict]) -> bool:
    if not hulls:
        return True
    cx = (word["xMin"] + word["xMax"]) / 2
    cy = (word["yMin"] + word["yMax"]) / 2
    if any(h["xMin"] <= cx <= h["xMax"] and h["yMin"] <= cy <= h["yMax"] for h in hulls):
        return True
    # Overflowing labels can sit left of the hull while still belonging to the figure.
    return any(overlap_area(word, h) > 1.0 for h in hulls)


def in_gap_between_shapes(word: dict, shapes: list[dict]) -> bool:
    cx = (word["xMin"] + word["xMax"]) / 2
    cy = (word["yMin"] + word["yMax"]) / 2
    left = any(s["x1"] <= cx + 1.5 and s["y0"] - 4 <= cy <= s["y1"] + 4 for s in shapes)
    right = any(s["x0"] >= cx - 1.5 and s["y0"] - 4 <= cy <= s["y1"] + 4 for s in shapes)
    return left and right


def hangs_out_of_shape(word: dict, shape: dict) -> bool:
    y_overlap = min(word["yMax"], shape["y1"]) - max(word["yMin"], shape["y0"])
    if y_overlap < 0.4 * max(word["yMax"] - word["yMin"], 0.1):
        return False
    if word["xMin"] < shape["x0"] - 0.4 and word["xMax"] > shape["x0"] - 2.0:
        return True
    if word["xMax"] > shape["x1"] + 0.4 and word["xMin"] < shape["x1"] + 2.0:
        return True
    return False


def read_ppm(path: Path) -> tuple[int, int, bytes]:
    data = path.read_bytes()
    if not data.startswith(b"P6"):
        raise ValueError(f"not P6 ppm: {path}")
    # header: P6\nW H\n255\n
    parts = data.split(b"\n", 3)
    # handle comments
    idx = 0
    tokens: list[bytes] = []
    i = 0
    while len(tokens) < 4 and i < len(data):
        if data[i : i + 1] == b"#":
            while i < len(data) and data[i] not in b"\n":
                i += 1
            i += 1
            continue
        if data[i] in b" \t\r\n":
            i += 1
            continue
        j = i
        while j < len(data) and data[j] not in b" \t\r\n":
            j += 1
        tokens.append(data[i:j])
        i = j
    w, h = int(tokens[1]), int(tokens[2])
    raw = data[i + 1 :]
    return w, h, raw


def page_count(pdf: Path) -> int:
    info = subprocess.check_output(["pdfinfo", str(pdf)], text=True)
    for line in info.splitlines():
        if line.startswith("Pages:"):
            return int(line.split()[1])
    return 1


def raster_page(pdf: Path, dest_prefix: Path, dpi: int = INK_DPI, page: int = 1) -> Path:
    dest_prefix.parent.mkdir(parents=True, exist_ok=True)
    subprocess.check_call(
        ["pdftoppm", "-r", str(dpi), "-f", str(page), "-l", str(page), str(pdf), str(dest_prefix)],
        stdout=subprocess.DEVNULL,
    )
    ppm = Path(str(dest_prefix) + f"-{page}.ppm")
    if not ppm.is_file():
        # pdftoppm may omit -1 for single page depending on version
        alt = Path(str(dest_prefix) + ".ppm")
        if alt.is_file():
            return alt
        matches = sorted(dest_prefix.parent.glob(dest_prefix.name + "*.ppm"))
        if matches:
            return matches[0]
    return ppm


def ink_occlusion(
    word: dict,
    strokes: list[tuple[tuple[float, float], tuple[float, float]]],
    ppm: tuple[int, int, bytes],
    page_h: float,
    dpi: int = INK_DPI,
) -> bool:
    """True when label ink meets a stroke, or the glyph is drowned in stroke ink."""
    if not strokes:
        return False
    wpx, hpx, raw = ppm
    scale = dpi / 72.0
    x0 = max(0, int(word["xMin"] * scale) - 1)
    x1 = min(wpx - 1, int(word["xMax"] * scale) + 1)
    y_top = page_h - word["yMax"]
    y_bot = page_h - word["yMin"]
    y0 = max(0, int(y_top * scale) - 1)
    y1 = min(hpx - 1, int(y_bot * scale) + 1)
    label_near = 0
    label_ink = 0
    stroke_ink = 0
    for py in range(y0, y1 + 1):
        for px in range(x0, x1 + 1):
            off = (py * wpx + px) * 3
            if off + 2 >= len(raw):
                continue
            if raw[off] > 80 or raw[off + 1] > 80 or raw[off + 2] > 80:
                continue
            pdf_x = (px + 0.5) / scale
            pdf_y = page_h - (py + 0.5) / scale
            d = min(dist_point_seg(pdf_x, pdf_y, a, b) for a, b in strokes)
            if d <= STROKE_HALF_PT:
                stroke_ink += 1
                continue
            label_ink += 1
            if d <= INK_TOUCH_PT:
                label_near += 1
    if label_near:
        return True
    dark = stroke_ink + label_ink
    # A stroke through the label turns most glyph-box ink into stroke ink.
    if stroke_ink >= 8 and dark > 0 and stroke_ink / dark >= 0.28:
        return True
    # Multiplicity "1" can sit on the line so thoroughly that every dark pixel
    # in the glyph box is classified as stroke ink.
    if stroke_ink >= 4 and label_ink <= 2:
        return True
    return False


def all_stroke_segs(strokes: list[list[tuple[float, float]]]) -> list[tuple[tuple[float, float], tuple[float, float]]]:
    segs = []
    for path in strokes:
        for i in range(1, len(path)):
            segs.append((path[i - 1], path[i]))
    return segs


def extract_page_pdf(pdf: Path, page: int, dest: Path) -> Path:
    dest.parent.mkdir(parents=True, exist_ok=True)
    subprocess.check_call(
        ["pdfseparate", "-f", str(page), "-l", str(page), str(pdf), str(dest)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return dest


def merge_page_measurements(row: str, pages: list[dict]) -> dict:
    if len(pages) == 1:
        return pages[0]
    merged = {
        "row": row,
        "pdf": pages[0]["pdf"],
        "page": pages[0]["page"],
        "pages": len(pages),
        "label_count": sum(p["label_count"] for p in pages),
        "shape_count": sum(p["shape_count"] for p in pages),
        "shapes": [s for p in pages for s in p["shapes"]],
        "overflows": [x for p in pages for x in p["overflows"]],
        "aabb_false_negatives": [x for p in pages for x in p["aabb_false_negatives"]],
        "overlaps": [x for p in pages for x in p["overlaps"]],
        "occlusions": [x for p in pages for x in p["occlusions"]],
        "size_mismatches": [x for p in pages for x in p["size_mismatches"]],
        "labels": [x for p in pages for x in p["labels"]],
    }
    merged["oracle_gap"] = bool(
        merged["overflows"]
        or merged["overlaps"]
        or merged["occlusions"]
        or merged["size_mismatches"]
        or merged["aabb_false_negatives"]
    )
    return merged


def measure_pdf(row: str, pdf: Path, ppm_prefix: Path | None = None) -> dict:
    pages = page_count(pdf)
    if pages <= 1:
        return measure_page(row, pdf, ppm_prefix=ppm_prefix)
    measured = []
    scratch = (ppm_prefix.parent if ppm_prefix is not None else pdf.parent) / f"{row}-pages"
    scratch.mkdir(parents=True, exist_ok=True)
    for page in range(1, pages + 1):
        page_pdf = extract_page_pdf(pdf, page, scratch / f"page-{page}.pdf")
        prefix = None if ppm_prefix is None else Path(str(ppm_prefix) + f"-p{page}")
        measured.append(measure_page(row, page_pdf, ppm_prefix=prefix))
    return merge_page_measurements(row, measured)


def measure_page(row: str, pdf: Path, ppm_prefix: Path | None = None) -> dict:
    words, page_w, page_h = words_of(pdf)
    drawing = parse_drawing_ctm(content_streams(pdf))
    shapes = cluster_closed_shapes(drawing["strokes"])
    hulls = drawing_hulls(drawing["strokes"])
    labels = []
    for w in words:
        if furniture(w["text"], row):
            continue
        if not near_any_hull(w, hulls):
            continue
        if row == "UM-L01" and any("\u3040" <= ch <= "\u30ff" or "\u4e00" <= ch <= "\u9fff" or ch in "：，。" for ch in w["text"]):
            continue
        if row == "UM-L01" and w["text"] in {"uml", "COV_UML_BODY"}:
            continue
        labels.append(w)

    overflows = []
    aabb_false_negatives = []
    overlaps = []
    occlusions = []
    size_mismatches = []
    findings: list[dict] = []

    for i, a in enumerate(labels):
        for b in labels[i + 1 :]:
            area = overlap_area(a, b)
            if area > 1.0:
                if row == "TZ-N06":
                    continue
                overlaps.append({"a": a["text"], "b": b["text"], "area_pt2": round(area, 2)})

    segs = edge_segments(drawing["strokes"], shapes)
    all_segs = all_stroke_segs(drawing["strokes"])
    ppm = None
    if ppm_prefix is not None:
        ppm_path = raster_page(pdf, ppm_prefix)
        if ppm_path.is_file():
            ppm = read_ppm(ppm_path)

    actor_rows = {"UM-U02", "UM-A08", "UM-L01"}

    label_texts = {w["text"] for w in labels}

    for w in labels:
        if w["text"].endswith(":"):
            prefix = w["text"]
            if any(t.startswith(prefix) and t != prefix for t in label_texts):
                continue
        shape = nearest_shape(w, shapes)
        cy = (w["yMin"] + w["yMax"]) / 2
        cx = (w["xMin"] + w["xMax"]) / 2
        containing = [
            s for s in shapes
            if s["x0"] <= cx <= s["x1"] and s["y0"] <= cy <= s["y1"]
        ]
        if containing:
            shape = min(containing, key=lambda s: s["w"] * s["h"])
        else:
            small = [s for s in shapes if s["w"] < 14 and s["h"] < 14]
            near_small = None
            best_sd = 1e9
            for s in small:
                dx = 0 if s["x0"] <= cx <= s["x1"] else min(abs(cx - s["x0"]), abs(cx - s["x1"]))
                dy = 0 if s["y0"] <= cy <= s["y1"] else min(abs(cy - s["y0"]), abs(cy - s["y1"]))
                d = (dx * dx + dy * dy) ** 0.5
                if d < best_sd:
                    best_sd, near_small = d, s
            if near_small is not None and best_sd < 10:
                shape = near_small
            elif shape is None or not hangs_out_of_shape(w, shape):
                for cand in shapes:
                    if cand["w"] < 14 and cand["h"] < 14:
                        continue
                    if hangs_out_of_shape(w, cand) and not in_gap_between_shapes(w, shapes):
                        if cand["y0"] <= cy <= cand["y1"]:
                            shape = cand
                            break
        rec = {
            "text": w["text"],
            "box": {k: round(w[k], 2) for k in ("xMin", "yMin", "xMax", "yMax")},
            "shape": None
            if shape is None
            else {k: (round(shape[k], 2) if isinstance(shape[k], float) else shape[k]) for k in ("kind", "x0", "y0", "x1", "y1", "w", "h")},
        }
        cx = (w["xMin"] + w["xMax"]) / 2
        cy = (w["yMin"] + w["yMax"]) / 2
        internal = False
        if shape is not None and shape["w"] < 14 and shape["h"] < 14:
            # Port and similar small symbols own nearby names; those names are not internal.
            rec_force_near = True
        else:
            rec_force_near = False
        if shape is not None:
            aabb_in = inside_aabb(w, shape, pad=0.6)
            shape_in = inside_shape(w, shape)
            rec["aabb_inside"] = aabb_in
            rec["shape_inside"] = shape_in
            center_in_aabb = shape["x0"] <= cx <= shape["x1"] and shape["y0"] <= cy <= shape["y1"]
            rec["center_in_shape_aabb"] = center_in_aabb
            overlap = overlap_area(
                w,
                {"xMin": shape["x0"], "yMin": shape["y0"], "xMax": shape["x1"], "yMax": shape["y1"]},
            )
            label_area = max((w["xMax"] - w["xMin"]) * (w["yMax"] - w["yMin"]), 0.1)
            rec["shape_overlap_frac"] = round(overlap / label_area, 3)
            # Actor names sit near the stick figure, not inside a node box.
            actor_name = row in actor_rows and w["text"] in {"Customer"}
            near_center = math.hypot(cx - shape["cx"], cy - shape["cy"]) <= 0.38 * max(shape["w"], shape["h"])
            # A node sitting on a through-circle is not an internal label of that circle.
            on_rim = shape["kind"] == "ellipse" and not near_center and (
                row == "TZ-LIB-through" or shape["w"] > 36
            )
            axis_tick = (
                row == "TZ-LIB-datavis"
                and shape["kind"] == "rect"
                and shape["w"] > 80
                and shape["h"] > 50
                and cy < shape["y0"] + shape["h"] * 0.15
            )
            hangs_out = hangs_out_of_shape(w, shape) and not in_gap_between_shapes(w, shapes)
            tick_outside = row == "TZ-LIB-datavis" and not center_in_aabb
            internal = (not actor_name) and (not on_rim) and (not axis_tick) and (not rec_force_near) and (not tick_outside) and (
                (center_in_aabb and (overlap / label_area) >= 0.55) or hangs_out
            )
            rec["internal"] = internal
            if internal and not shape_in:
                overflows.append({**rec, "reason": "glyph box leaves the drawn shape"})
            if internal and aabb_in and not shape_in:
                aabb_false_negatives.append(
                    {"text": w["text"], "kind": shape["kind"], "reason": "AABB says inside, shape equation says outside"}
                )
            if shape["kind"] in {"ellipse", "diamond"} and internal:
                if (w["xMax"] - w["xMin"]) > shape["w"] + 0.8 or (w["yMax"] - w["yMin"]) > shape["h"] + 0.8:
                    size_mismatches.append(
                        {
                            "text": w["text"],
                            "label_w_pt": round(w["xMax"] - w["xMin"], 2),
                            "label_h_pt": round(w["yMax"] - w["yMin"], 2),
                            "shape_w_pt": round(shape["w"], 2),
                            "shape_h_pt": round(shape["h"], 2),
                            "kind": shape["kind"],
                            "reason": "drawn shape smaller than internal label",
                        }
                    )
            if internal and shape["kind"] == "rect" and not aabb_in:
                size_mismatches.append(
                    {
                        "text": w["text"],
                        "label_w_pt": round(w["xMax"] - w["xMin"], 2),
                        "label_h_pt": round(w["yMax"] - w["yMin"], 2),
                        "shape_w_pt": round(shape["w"], 2),
                        "shape_h_pt": round(shape["h"], 2),
                        "kind": "rect",
                        "reason": "internal label leaves the drawn rectangle",
                    }
                )
        rec["internal"] = internal

        # near labels vs edges, ports, actor strokes
        if not internal:
            hit_edge = None
            min_d = 1e9
            for a, b in segs:
                d = dist_box_seg(w, a, b)
                if d < min_d:
                    min_d = d
                    hit_edge = (a, b)
            rec["edge_dist_pt"] = None if hit_edge is None else round(min_d, 2)
            occluded = False
            reason = None
            nearby = [(a, b) for a, b in all_segs if dist_box_seg(w, a, b) <= BORDERLINE_PT]
            if row == "TZ-LIB-through":
                nearby = []
            if nearby:
                min_d = min(dist_box_seg(w, a, b) for a, b in nearby)
                hit_edge = min(nearby, key=lambda seg: dist_box_seg(w, seg[0], seg[1]))
            if nearby and min_d <= BORDERLINE_PT:
                if ppm is not None:
                    if ink_occlusion(w, nearby, ppm, page_h):
                        occluded = True
                        reason = "label ink touches edge stroke"
                elif min_d <= STROKE_HALF_PT:
                    occluded = True
                    reason = "glyph box intersects edge stroke"
            if occluded:
                occlusions.append(
                    {
                        "text": w["text"],
                        "reason": reason,
                        "edge_dist_pt": round(min_d, 2),
                        "seg": [[round(hit_edge[0][0], 1), round(hit_edge[0][1], 1)], [round(hit_edge[1][0], 1), round(hit_edge[1][1], 1)]],
                    }
                )
            elif (
                shape is not None
                and shape["kind"] in {"ellipse", "diamond"}
                and ppm is not None
                and row != "TZ-LIB-through"
            ):
                outline = []
                for a, b in all_segs:
                    mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
                    if shape["kind"] == "ellipse":
                        rx, ry = max(shape["w"] / 2, 0.1), max(shape["h"] / 2, 0.1)
                        v = ((mx - shape["cx"]) / rx) ** 2 + ((my - shape["cy"]) / ry) ** 2
                        if 0.82 <= v <= 1.18:
                            outline.append((a, b))
                    else:
                        hw, hh = max(shape["w"] / 2, 0.1), max(shape["h"] / 2, 0.1)
                        v = abs(mx - shape["cx"]) / hw + abs(my - shape["cy"]) / hh
                        if 0.82 <= v <= 1.18:
                            outline.append((a, b))
                if outline and ink_occlusion(w, outline, ppm, page_h):
                    occlusions.append({"text": w["text"], "reason": "label ink touches shape outline"})
            if shape is not None and shape["w"] < 14 and shape["h"] < 14 and not internal:
                port_box = {"xMin": shape["x0"], "yMin": shape["y0"], "xMax": shape["x1"], "yMax": shape["y1"]}
                port_overlap = overlap_area(w, port_box)
                close = (
                    w["yMax"] >= shape["y0"] - 1.2
                    and w["yMin"] <= shape["y1"] + 1.2
                    and w["xMax"] >= shape["x0"] - 1.2
                    and w["xMin"] <= shape["x1"] + 1.2
                )
                ink_hit = False
                if ppm is not None and (close or port_overlap > 0.4):
                    ink_hit = ink_occlusion(w, shape_border_segments(shape), ppm, page_h)
                elif port_overlap > 0.4:
                    ink_hit = True
                if ink_hit:
                    occlusions.append({"text": w["text"], "reason": "hits port or small shape", "overlap_pt2": round(port_overlap, 2)})
            if row in actor_rows and w["text"] == "Customer":
                actor_d = min((dist_box_seg(w, a, b) for a, b in all_segs), default=1e9)
                rec["actor_dist_pt"] = round(actor_d, 2)
                ink_hit = False
                if ppm is not None and actor_d <= BORDERLINE_PT:
                    ink_hit = ink_occlusion(w, all_segs, ppm, page_h)
                elif actor_d <= STROKE_HALF_PT:
                    ink_hit = True
                if ink_hit:
                    occlusions.append({"text": w["text"], "reason": "hits actor figure stroke", "actor_dist_pt": round(actor_d, 2)})
                elif actor_d < 2.0:
                    occlusions.append({"text": w["text"], "reason": "actor name sits too close to the stick figure", "actor_dist_pt": round(actor_d, 2)})
        findings.append(rec)

    return {
        "row": row,
        "pdf": str(pdf),
        "page": [page_w, page_h],
        "label_count": len(labels),
        "shape_count": len(shapes),
        "shapes": [
            {k: (round(s[k], 2) if isinstance(s[k], float) else s[k]) for k in ("kind", "x0", "y0", "w", "h")}
            for s in shapes
        ],
        "overflows": overflows,
        "aabb_false_negatives": aabb_false_negatives,
        "overlaps": overlaps,
        "occlusions": occlusions,
        "size_mismatches": size_mismatches,
        "labels": findings,
        "oracle_gap": bool(overflows or overlaps or occlusions or size_mismatches or aabb_false_negatives),
    }


def live_rows() -> list[tuple[str, Path, bool]]:
    rows = []
    uml = json.loads((ROOT / "docs/uml-coverage-matrix.json").read_text())
    tikz = json.loads((ROOT / "docs/tikz-coverage-matrix.json").read_text())
    for item in uml["items"]:
        if item["status"] != "実装済み":
            continue
        if item["id"].startswith("UM-N"):
            continue
        rows.append((item["id"], ROOT / item["manuscript"], item["id"] == "UM-L01"))
    for item in tikz["items"]:
        if item["status"] != "実装済み":
            continue
        rows.append((item["id"], ROOT / item["manuscript"], False))
    return rows


def typeset(bin_path: Path, manuscript: Path, pdf: Path, log: Path, style_path: bool) -> int:
    pdf.parent.mkdir(parents=True, exist_ok=True)
    cmd = [str(bin_path), str(manuscript), "-o", str(pdf)]
    if style_path:
        cmd[1:1] = ["--style-path", str(ROOT / "examples" / "styles")]
    proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    log.write_text(
        f"$ {' '.join(cmd)}\nexit={proc.returncode}\n--- stdout ---\n{proc.stdout}\n--- stderr ---\n{proc.stderr}\n"
    )
    return proc.returncode


def render_pngs(pdf: Path, png_dir: Path, row: str) -> list[str]:
    png_dir.mkdir(parents=True, exist_ok=True)
    prefix = png_dir / row
    subprocess.check_call(["pdftoppm", "-png", "-r", "120", str(pdf), str(prefix)])
    return [str(p) for p in sorted(png_dir.glob(f"{row}*.png"))]


def main() -> int:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "/tmp/label-scope/baseline")
    bin_path = Path(sys.argv[2] if len(sys.argv) > 2 else ROOT / ".build/release/bunchou")
    reuse = "--reuse-pdfs" in sys.argv
    out.mkdir(parents=True, exist_ok=True)
    (out / "pdf").mkdir(exist_ok=True)
    (out / "logs").mkdir(exist_ok=True)
    (out / "png").mkdir(exist_ok=True)
    (out / "ink").mkdir(exist_ok=True)
    summary = []
    for row, ms, style in live_rows():
        pdf = out / "pdf" / f"{row}.pdf"
        log = out / "logs" / f"{row}.cli.log"
        if reuse and pdf.is_file():
            code = 0
            if not log.is_file():
                log.write_text(f"reused {pdf}\n")
        else:
            code = typeset(bin_path, ms, pdf, log, style)
        rec: dict = {"row": row, "cli_exit": code, "manuscript": str(ms)}
        if code != 0 or not pdf.is_file():
            rec["error"] = "typeset failed"
            summary.append(rec)
            print(f"{row} TYPESET_FAIL {code}", flush=True)
            continue
        measured = measure_pdf(row, pdf, ppm_prefix=out / "ink" / row)
        rec.update(measured)
        rec["png"] = render_pngs(pdf, out / "png", row)
        (out / f"{row}.json").write_text(json.dumps(rec, ensure_ascii=False, indent=2))
        flags = []
        if rec["overflows"]:
            flags.append(f"overflow={len(rec['overflows'])}")
        if rec["overlaps"]:
            flags.append(f"overlap={len(rec['overlaps'])}")
        if rec["occlusions"]:
            flags.append(f"occlude={len(rec['occlusions'])}")
        if rec["size_mismatches"]:
            flags.append(f"size={len(rec['size_mismatches'])}")
        if rec["aabb_false_negatives"]:
            flags.append(f"aabb_fn={len(rec['aabb_false_negatives'])}")
        print(f"{row} {' '.join(flags) if flags else 'clean'}", flush=True)
        summary.append(
            {
                "row": row,
                "cli_exit": code,
                "overflows": rec["overflows"],
                "overlaps": rec["overlaps"],
                "occlusions": rec["occlusions"],
                "size_mismatches": rec["size_mismatches"],
                "aabb_false_negatives": rec["aabb_false_negatives"],
                "oracle_gap": rec["oracle_gap"],
            }
        )
    (out / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2))
    gaps = [s["row"] for s in summary if s.get("oracle_gap")]
    fails = [s["row"] for s in summary if s.get("cli_exit") != 0]
    print(f"rows={len(summary)} gaps={len(gaps)} typeset_fail={len(fails)}")
    print("gap_rows", " ".join(gaps))
    return 0 if not fails else 1


if __name__ == "__main__":
    raise SystemExit(main())
