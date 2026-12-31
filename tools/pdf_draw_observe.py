#!/usr/bin/env python3
"""Observe PDF drawing operators: strokes, fills, clips, dashes, glyphs."""
from __future__ import annotations

import math
import re
import subprocess
import zlib
from pathlib import Path

PT_PER_CM = 72.0 / 2.54


def content_streams(pdf: Path) -> str:
    data = pdf.read_bytes()
    parts: list[str] = []
    for match in re.finditer(rb"stream\r?\n(.*?)\r?\nendstream", data, re.S):
        raw = match.group(1)
        try:
            text = zlib.decompress(raw)
        except zlib.error:
            text = raw
        if text.startswith(b"OTTO") or b"CFF " in text[:32]:
            continue
        if b" Tf" in text or b" m\n" in text or b" m " in text or b" re" in text or b" sh" in text:
            parts.append(text.decode("latin-1", errors="replace"))
    return "\n".join(parts)


def _tokens(content: str) -> list[str]:
    spaced = (
        content.replace("\n", " ")
        .replace("[", " [ ")
        .replace("]", " ] ")
    )
    return spaced.split()


def parse_drawing(content: str) -> dict:
    tokens = _tokens(content)
    stack: list[float] = []
    path: list[tuple[float, float]] = []
    strokes: list[list[tuple[float, float]]] = []
    fills: list[list[tuple[float, float]]] = []
    clips = 0
    dashed = False
    dash_ops = 0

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
            dash: list[str] = []
            i += 1
            while i < len(tokens) and tokens[i] != "]":
                dash.append(tokens[i])
                i += 1
            if i + 2 < len(tokens) and tokens[i + 2] == "d":
                if any(part not in {"", "0"} for part in dash):
                    dashed = True
                dash_ops += 1
                i += 2
            i += 1
            continue
        if re.fullmatch(r"[-+]?\d*\.?\d+", tok):
            stack.append(float(tok))
            i += 1
            continue
        if tok == "m":
            vals = nums(2)
            if vals:
                path = [(vals[0], vals[1])]
        elif tok == "l":
            vals = nums(2)
            if vals:
                path.append((vals[0], vals[1]))
        elif tok == "c":
            vals = nums(6)
            if vals:
                path.append((vals[4], vals[5]))
        elif tok == "h":
            if path:
                path.append(path[0])
        elif tok == "re":
            vals = nums(4)
            if vals:
                x, y, w, h = vals
                path = [(x, y), (x + w, y), (x + w, y + h), (x, y + h), (x, y)]
        elif tok in {"f", "f*", "F"}:
            if path:
                fills.append(path[:])
            path = []
        elif tok == "S":
            if path:
                strokes.append(path[:])
            path = []
        elif tok == "s":
            if path:
                path.append(path[0])
                strokes.append(path[:])
            path = []
        elif tok in {"W", "W*"}:
            clips += 1
        elif tok == "n":
            path = []
        elif tok in {"q", "Q", "BT", "ET", "rg", "RG", "w", "cm", "gs", "cs", "scn", "SCN"}:
            stack = []
        else:
            if tok not in {"Tj", "TJ", "Td", "TD", "Tm", "Tf", "Tr", "Tc", "Tw", "Tz", "TL"}:
                stack = []
        i += 1
    return {
        "strokes": strokes,
        "fills": fills,
        "clips": clips,
        "dashed": dashed,
        "dash_ops": dash_ops,
    }


def unique_points(path: list[tuple[float, float]], eps: float = 0.6) -> list[tuple[float, float]]:
    out: list[tuple[float, float]] = []
    for point in path:
        if not out or math.hypot(point[0] - out[-1][0], point[1] - out[-1][1]) > eps:
            out.append(point)
    if len(out) >= 2 and math.hypot(out[0][0] - out[-1][0], out[0][1] - out[-1][1]) <= eps:
        out = out[:-1]
    return out


def path_bbox(path: list[tuple[float, float]]) -> tuple[float, float, float, float]:
    xs = [p[0] for p in path]
    ys = [p[1] for p in path]
    return min(xs), min(ys), max(xs), max(ys)


def path_diag(path: list[tuple[float, float]]) -> float:
    if not path:
        return 0.0
    x0, y0, x1, y1 = path_bbox(path)
    return math.hypot(x1 - x0, y1 - y0)


def connected_short_strokes(strokes: list[list[tuple[float, float]]], max_len: float = 18.0) -> list[list[tuple[float, float]]]:
    segs = []
    for path in strokes:
        pts = unique_points(path)
        if len(pts) == 2 and path_diag(pts) <= max_len:
            segs.append(pts)
        elif 3 <= len(pts) <= 5 and path_diag(pts) <= max_len * 2:
            segs.append(pts)
    return segs


def count_closed_from_segments(strokes: list[list[tuple[float, float]]], n: int, max_diag: float = 28.0) -> int:
    segs = []
    for path in strokes:
        pts = unique_points(path)
        if len(pts) == 2 and 1.5 < path_diag(pts) < max_diag:
            segs.append((pts[0], pts[1]))
        elif len(pts) == n and path_diag(pts) < max_diag:
            return 1
    found = 0
    used = [False] * len(segs)

    def near(a: tuple[float, float], b: tuple[float, float]) -> bool:
        return math.hypot(a[0] - b[0], a[1] - b[1]) < 1.4

    for i, (a, b) in enumerate(segs):
        if used[i]:
            continue
        chain = [a, b]
        used_local = {i}
        progressed = True
        while progressed and len(chain) <= n:
            progressed = False
            for j, (c, d) in enumerate(segs):
                if j in used_local:
                    continue
                if near(chain[-1], c):
                    chain.append(d)
                    used_local.add(j)
                    progressed = True
                    break
                if near(chain[-1], d):
                    chain.append(c)
                    used_local.add(j)
                    progressed = True
                    break
        if len(used_local) == n and near(chain[0], chain[-1]):
            found += 1
            for j in used_local:
                used[j] = True
    return found


def fill_ngons(fills: list[list[tuple[float, float]]], n: int, max_diag: float = 36.0) -> int:
    count = 0
    for path in fills:
        pts = unique_points(path)
        if len(pts) == n and 3 < path_diag(pts) < max_diag:
            count += 1
    return count


def _near_seg(a: list[tuple[float, float]], b: list[tuple[float, float]], eps: float = 3.0) -> bool:
    return min(
        math.hypot(a[0][0] - b[0][0], a[0][1] - b[0][1]),
        math.hypot(a[0][0] - b[1][0], a[0][1] - b[1][1]),
        math.hypot(a[1][0] - b[0][0], a[1][1] - b[0][1]),
        math.hypot(a[1][0] - b[1][0], a[1][1] - b[1][1]),
    ) < eps


def _cluster_segments(segs: list[list[tuple[float, float]]]) -> list[list[list[tuple[float, float]]]]:
    used = [False] * len(segs)
    clusters: list[list[list[tuple[float, float]]]] = []
    for i in range(len(segs)):
        if used[i]:
            continue
        stack = [i]
        used[i] = True
        cluster = [segs[i]]
        while stack:
            k = stack.pop()
            for j in range(len(segs)):
                if used[j]:
                    continue
                if _near_seg(segs[k], segs[j]):
                    used[j] = True
                    stack.append(j)
                    cluster.append(segs[j])
        clusters.append(cluster)
    return clusters


def points_fit_ellipse(pts: list[tuple[float, float]], max_residual: float = 0.22) -> bool:
    if len(pts) < 8:
        return False
    x0, y0, x1, y1 = path_bbox(pts)
    w, h = x1 - x0, y1 - y0
    if w <= 4 or h <= 4:
        return False
    cx = (x0 + x1) / 2
    cy = (y0 + y1) / 2
    rx = w / 2
    ry = h / 2
    residuals = []
    for x, y in pts:
        value = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
        residuals.append(abs(value - 1.0))
    residuals.sort()
    mid = residuals[len(residuals) // 2]
    return mid <= max_residual


def _axis_aligned_side(a: tuple[float, float], b: tuple[float, float], tol_deg: float = 12.0) -> bool:
    ang = abs(math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))) % 180.0
    return min(ang, abs(ang - 90.0), abs(ang - 180.0)) < tol_deg


def count_hollow_diamonds(strokes: list[list[tuple[float, float]]]) -> int:
    segs: list[tuple[tuple[float, float], tuple[float, float]]] = []
    found = 0
    for path in strokes:
        pts = unique_points(path)
        if len(pts) == 2 and path_diag(pts) > 1.5:
            segs.append((pts[0], pts[1]))
        elif len(pts) == 4 and path_diag(pts) > 3:
            sides = [(pts[i], pts[(i + 1) % 4]) for i in range(4)]
            if not all(_axis_aligned_side(a, b) for a, b in sides):
                found += 1
    used = [False] * len(segs)

    def near(a: tuple[float, float], b: tuple[float, float]) -> bool:
        return math.hypot(a[0] - b[0], a[1] - b[1]) < 1.4

    for i, (a, b) in enumerate(segs):
        if used[i]:
            continue
        chain = [a, b]
        used_local = {i}
        progressed = True
        while progressed and len(chain) <= 4:
            progressed = False
            for j, (c, d) in enumerate(segs):
                if j in used_local:
                    continue
                if near(chain[-1], c):
                    chain.append(d)
                    used_local.add(j)
                    progressed = True
                    break
                if near(chain[-1], d):
                    chain.append(c)
                    used_local.add(j)
                    progressed = True
                    break
        if len(used_local) == 4 and near(chain[0], chain[-1]):
            sides = [(chain[k], chain[k + 1]) for k in range(4)]
            if not all(_axis_aligned_side(p, q) for p, q in sides):
                found += 1
                for j in used_local:
                    used[j] = True
    return found


def circle_like_strokes(strokes: list[list[tuple[float, float]]]) -> int:
    count = 0
    for path in strokes:
        pts = unique_points(path, eps=0.35)
        if points_fit_ellipse(pts):
            count += 1
    # Bunchou paints circles and ellipses as many short stroke segments. Cluster
    # them so a stick-man head and a wide use-case ellipse on the same page both count.
    shorts = []
    for path in strokes:
        pts = unique_points(path)
        if len(pts) == 2 and 0.8 < path_diag(pts) < 8.0:
            shorts.append(pts)
    for cluster in _cluster_segments(shorts):
        if len(cluster) < 12:
            continue
        pts = [p for seg in cluster for p in seg]
        if points_fit_ellipse(pts):
            count += 1
            continue
        # A bullseye can cluster with the short arrow that touches it. The
        # stretched box then fails the ellipse equation, while the old
        # near-square window still sees the ring.
        x0, y0, x1, y1 = path_bbox(pts)
        w, h = x1 - x0, y1 - y0
        if w > 4 and h > 4 and 0.55 < h / max(w, 0.1) < 1.8:
            count += 1
    return count


def stroke_segments(strokes: list[list[tuple[float, float]]]) -> list[tuple[tuple[float, float], tuple[float, float]]]:
    segs = []
    for path in strokes:
        pts = unique_points(path)
        for i in range(1, len(pts)):
            segs.append((pts[i - 1], pts[i]))
    return segs


def longest_stroke_cm(strokes: list[list[tuple[float, float]]]) -> tuple[float, float, float]:
    best = (0.0, 0.0, 0.0)
    for a, b in stroke_segments(strokes):
        dx = (b[0] - a[0]) / PT_PER_CM
        dy = (b[1] - a[1]) / PT_PER_CM
        length = math.hypot(dx, dy)
        if length > best[2]:
            best = (dx, dy, length)
    return best


def raster_page(pdf: Path, dest_prefix: Path, dpi: int = 120) -> list[Path]:
    dest_prefix.parent.mkdir(parents=True, exist_ok=True)
    subprocess.check_call(["pdftoppm", "-png", "-r", str(dpi), str(pdf), str(dest_prefix)])
    return sorted(dest_prefix.parent.glob(dest_prefix.name + "*.png"))


def png_ink_bbox(png: Path) -> tuple[int, int, int, int, int, int] | None:
    data = png.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    pos = 8
    width = height = 0
    bit_depth = color_type = 0
    idat = bytearray()
    while pos < len(data):
        length = int.from_bytes(data[pos : pos + 4], "big")
        tag = data[pos + 4 : pos + 8]
        chunk = data[pos + 8 : pos + 8 + length]
        pos += 12 + length
        if tag == b"IHDR":
            width = int.from_bytes(chunk[0:4], "big")
            height = int.from_bytes(chunk[4:8], "big")
            bit_depth = chunk[8]
            color_type = chunk[9]
        elif tag == b"IDAT":
            idat.extend(chunk)
        elif tag == b"IEND":
            break
    if bit_depth != 8 or color_type not in {2, 6}:
        return None
    raw = zlib.decompress(bytes(idat))
    bpp = 3 if color_type == 2 else 4
    stride = width * bpp
    rows = []
    i = 0
    prev = bytearray(stride)
    for _ in range(height):
        filt = raw[i]
        scan = bytearray(raw[i + 1 : i + 1 + stride])
        i += 1 + stride
        if filt == 1:
            for x in range(stride):
                left = scan[x - bpp] if x >= bpp else 0
                scan[x] = (scan[x] + left) & 255
        elif filt == 2:
            for x in range(stride):
                scan[x] = (scan[x] + prev[x]) & 255
        elif filt == 3:
            for x in range(stride):
                left = scan[x - bpp] if x >= bpp else 0
                scan[x] = (scan[x] + ((left + prev[x]) // 2)) & 255
        elif filt == 4:
            for x in range(stride):
                a = scan[x - bpp] if x >= bpp else 0
                b = prev[x]
                c = prev[x - bpp] if x >= bpp else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
                scan[x] = (scan[x] + pr) & 255
        rows.append(scan)
        prev = scan
    min_x, min_y, max_x, max_y = width, height, -1, -1
    for y, scan in enumerate(rows):
        for x in range(width):
            o = x * bpp
            if scan[o] < 250 or scan[o + 1] < 250 or scan[o + 2] < 250:
                min_x = min(min_x, x)
                min_y = min(min_y, y)
                max_x = max(max_x, x)
                max_y = max(max_y, y)
    if max_x < 0:
        return None
    return min_x, min_y, max_x, max_y, width, height


def observe_pdf(pdf: Path) -> dict:
    content = content_streams(pdf)
    drawing = parse_drawing(content)
    text = subprocess.check_output(["pdftotext", str(pdf), "-"], text=True)
    info = subprocess.check_output(["pdfinfo", str(pdf)], text=True)
    pages = 0
    page_pt = (0.0, 0.0)
    for line in info.splitlines():
        if line.startswith("Pages:"):
            pages = int(line.split(":", 1)[1])
        if line.startswith("Page size:"):
            parts = line.split()
            page_pt = (float(parts[2]), float(parts[4]))
    strokes = drawing["strokes"]
    fills = drawing["fills"]
    dx, dy, length = longest_stroke_cm(strokes)
    ink_pts = [p for path in strokes + fills for p in path]
    ink_bbox = None
    if ink_pts:
        x0, y0, x1, y1 = path_bbox(ink_pts)
        ink_bbox = {
            "min_x_cm": x0 / PT_PER_CM,
            "min_y_cm": y0 / PT_PER_CM,
            "max_x_cm": x1 / PT_PER_CM,
            "max_y_cm": y1 / PT_PER_CM,
            "width_cm": (x1 - x0) / PT_PER_CM,
            "height_cm": (y1 - y0) / PT_PER_CM,
        }
    return {
        "pages": pages,
        "page_pt": page_pt,
        "text": text,
        "stroke_count": len(strokes),
        "fill_count": len(fills),
        "clips": drawing["clips"],
        "dashed": drawing["dashed"],
        "hollow_triangles": count_closed_from_segments(strokes, 3),
        "filled_triangles": fill_ngons(fills, 3),
        "hollow_diamonds": count_hollow_diamonds(strokes),
        "filled_diamonds": fill_ngons(fills, 4, max_diag=28.0),
        "circle_like": circle_like_strokes(strokes),
        "short_strokes": sum(1 for a, b in stroke_segments(strokes) if math.hypot(a[0] - b[0], a[1] - b[1]) < 16),
        "longest_dx_cm": dx,
        "longest_dy_cm": dy,
        "longest_len_cm": length,
        "ink_bbox": ink_bbox,
        "has_shading": b"/Shading" in pdf.read_bytes() or " sh" in content,
        "has_pattern": b"/Pattern" in pdf.read_bytes() or "/Pattern" in content,
        "has_soft_mask": b"/SMask" in pdf.read_bytes(),
        "content": content,
    }
