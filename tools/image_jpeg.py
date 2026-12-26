#!/usr/bin/env python3
"""PNG/JPEG を読み、PDF 用の JPEG か生 RGB を書く。"""
import json
import struct
import subprocess
import sys
import zlib
from pathlib import Path

src, dst, meta = sys.argv[1:4]
src_path = Path(src)
if not src_path.exists():
    Path(meta).write_text(json.dumps({"ok": False, "error": "missing"}), encoding="utf-8")
    sys.exit(0)

data = src_path.read_bytes()

def write_meta(ok, **kw):
    Path(meta).write_text(json.dumps({"ok": ok, **kw}), encoding="utf-8")

if data[:3] == b"\xff\xd8\xff":
    Path(dst).write_bytes(data)
    w = h = 0
    i = 2
    while i < len(data) - 8:
        if data[i] != 0xFF:
            i += 1
            continue
        marker = data[i + 1]
        if marker in (0xC0, 0xC1, 0xC2):
            h = int.from_bytes(data[i + 5:i + 7], "big")
            w = int.from_bytes(data[i + 7:i + 9], "big")
            break
        if marker in (0xD8, 0xD9):
            i += 2
            continue
        seglen = int.from_bytes(data[i + 2:i + 4], "big")
        i += 2 + seglen
    write_meta(True, width=w, height=h, format="jpeg")
    sys.exit(0)

if data[:8] != b"\x89PNG\r\n\x1a\n":
    # Ghostscript に任せる
    subprocess.check_call([
        "gs", "-dSAFER", "-dBATCH", "-dNOPAUSE",
        "-sDEVICE=jpeg", "-dJPEGQ=85",
        f"-sOutputFile={dst}", str(src_path),
    ])
    write_meta(True, width=0, height=0, format="jpeg")
    sys.exit(0)

# PNG decode (8bit RGB/RGBA, non-interlaced)
pos = 8
w = h = bit = color = 0
idat = b""
while pos + 8 <= len(data):
    ln = struct.unpack(">I", data[pos:pos + 4])[0]
    tag = data[pos + 4:pos + 8]
    chunk = data[pos + 8:pos + 8 + ln]
    pos += 12 + ln
    if tag == b"IHDR":
        w, h, bit, color, comp, filt, inter = struct.unpack(">IIBBBBB", chunk)
        if bit != 8 or inter != 0 or color not in (2, 6):
            write_meta(False, error="unsupported png")
            sys.exit(0)
    elif tag == b"IDAT":
        idat += chunk
    elif tag == b"IEND":
        break

raw = zlib.decompress(idat)
bpp = 3 if color == 2 else 4
stride = w * bpp
rows = []
prev = bytearray(stride)
i = 0
for _ in range(h):
    f = raw[i]
    i += 1
    row = bytearray(raw[i:i + stride])
    i += stride
    if f == 1:
        for x in range(stride):
            left = row[x - bpp] if x >= bpp else 0
            row[x] = (row[x] + left) & 255
    elif f == 2:
        for x in range(stride):
            row[x] = (row[x] + prev[x]) & 255
    elif f == 3:
        for x in range(stride):
            left = row[x - bpp] if x >= bpp else 0
            row[x] = (row[x] + ((left + prev[x]) // 2)) & 255
    elif f == 4:
        def paeth(a, b, c):
            p = a + b - c
            pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
            if pa <= pb and pa <= pc:
                return a
            if pb <= pc:
                return b
            return c
        for x in range(stride):
            a = row[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            row[x] = (row[x] + paeth(a, b, c)) & 255
    rows.append(row)
    prev = row

rgb = bytearray()
for row in rows:
    if bpp == 3:
        rgb.extend(row)
    else:
        for x in range(0, stride, 4):
            rgb.extend(row[x:x + 3])

raw_path = Path(dst).with_suffix(".rgb")
raw_path.write_bytes(rgb)
write_meta(True, width=w, height=h, format="rgb", path=str(raw_path))
