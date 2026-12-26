#!/usr/bin/env python3
"""Extract a PDF page as a Form XObject plus dependent objects."""
import json
import re
import subprocess
import sys
import zlib
from pathlib import Path


def rewrite_uncompressed(src: Path, dst: Path) -> None:
    subprocess.check_call(
        [
            "gs", "-dSAFER", "-dBATCH", "-dNOPAUSE",
            "-sDEVICE=pdfwrite", "-dCompatibilityLevel=1.4",
            "-dCompressStreams=false", "-dCompressPages=false",
            f"-sOutputFile={dst}", str(src),
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def parse_objects(data: bytes) -> dict:
    objects = {}
    for m in re.finditer(rb"(\d+)\s+0\s+obj\b(.*?)\bendobj", data, re.S):
        objects[int(m.group(1))] = m.group(2).strip()
    return objects


def split_stream(obj: bytes):
    m = re.search(rb"stream\r?\n", obj)
    if not m:
        return obj.strip(), None
    dict_part = obj[: m.start()].strip()
    rest = obj[m.end() :]
    end = rest.rfind(b"endstream")
    body = rest[:end]
    if body.endswith(b"\r\n"):
        body = body[:-2]
    elif body.endswith(b"\n") or body.endswith(b"\r"):
        body = body[:-1]
    length_m = re.search(rb"/Length\s+(\d+)\s+0\s+R", dict_part)
    if length_m:
        # keep body as written; uncompressed rewrite uses direct streams mostly
        pass
    if b"/FlateDecode" in dict_part:
        body = zlib.decompress(body)
        dict_part = re.sub(rb"/Filter\s*/FlateDecode", b"", dict_part)
        dict_part = re.sub(rb"/Filter\s*\[\s*/FlateDecode\s*\]", b"", dict_part)
    dict_part = re.sub(rb"/Length\s+\d+\s+0\s+R", b"", dict_part)
    dict_part = re.sub(rb"/Length\s+\d+", b"", dict_part)
    return dict_part, body


def refs_in(dict_part: bytes):
    return [int(x) for x in re.findall(rb"(\d+)\s+0\s+R", dict_part)]


def page_object(objects: dict):
    for oid, obj in objects.items():
        compact = obj.replace(b" ", b"").replace(b"\n", b"")
        if b"/Type/Page" in compact and b"/Type/Pages" not in compact:
            return oid, obj
    raise RuntimeError("no page")


def media_box(page: bytes):
    m = re.search(
        rb"/MediaBox\s*\[\s*([0-9.+-]+)\s+([0-9.+-]+)\s+([0-9.+-]+)\s+([0-9.+-]+)\s*\]",
        page,
    )
    if not m:
        raise RuntimeError("no MediaBox")
    return [float(m.group(i)) for i in range(1, 5)]


def main() -> None:
    src, out_json, work = sys.argv[1:4]
    work_path = Path(work)
    work_path.mkdir(parents=True, exist_ok=True)
    rewritten = work_path / "flat.pdf"
    rewrite_uncompressed(Path(src), rewritten)
    objects = parse_objects(rewritten.read_bytes())
    pid, page = page_object(objects)
    box = media_box(page)
    dict_part, body = split_stream(page)
    if body is not None:
        raise RuntimeError("page should not be a stream")

    needed = []
    seen = set()

    def collect(oid: int):
        if oid in seen or oid not in objects:
            return
        seen.add(oid)
        d, s = split_stream(objects[oid])
        for ref in refs_in(d):
            collect(ref)
        needed.append(oid)

    contents = []
    m = re.search(rb"/Contents\s*(\d+)\s+0\s+R", page)
    if m:
        contents = [int(m.group(1))]
    else:
        m = re.search(rb"/Contents\s*\[(.*?)\]", page, re.S)
        if m:
            contents = [int(x) for x in re.findall(rb"(\d+)\s+0\s+R", m.group(1))]
    resources_ref = re.search(rb"/Resources\s*(\d+)\s+0\s+R", page)
    if resources_ref:
        collect(int(resources_ref.group(1)))
    else:
        rm = re.search(rb"/Resources\s*<<", page)
        if rm:
            # inline resources: collect refs inside the resource dict
            start = page.find(b"<<", rm.start())
            depth = 0
            i = start
            end = None
            while i < len(page):
                if page[i : i + 2] == b"<<":
                    depth += 1
                    i += 2
                    continue
                if page[i : i + 2] == b">>":
                    depth -= 1
                    i += 2
                    if depth == 0:
                        end = i
                        break
                    continue
                i += 1
            res = page[start:end]
            for ref in refs_in(res):
                collect(ref)
            resources_inline = res.decode("latin1")
        else:
            resources_inline = "<< >>"
            res = b"<< >>"
    if resources_ref:
        resources_inline = None

    content_bytes = b""
    for cid in contents:
        d, s = split_stream(objects[cid])
        content_bytes += (s or b"") + b"\n"
        # content streams may reference nothing else
    content_path = work_path / "content.bin"
    content_path.write_bytes(content_bytes)

    dumped = []
    for oid in needed:
        d, s = split_stream(objects[oid])
        item = {"id": oid, "dict": d.decode("latin1")}
        if s is not None:
            p = work_path / f"obj-{oid}.bin"
            p.write_bytes(s)
            item["stream"] = str(p)
        dumped.append(item)

    page_dict = page.decode("latin1")
    meta = {
        "ok": True,
        "bbox": box,
        "width": box[2] - box[0],
        "height": box[3] - box[1],
        "content": str(content_path),
        "page": page_dict,
        "resourcesInline": resources_inline,
        "objects": dumped,
    }
    Path(out_json).write_text(json.dumps(meta), encoding="utf-8")


if __name__ == "__main__":
    try:
        main()
    except Exception as e:
        Path(sys.argv[2]).write_text(json.dumps({"ok": False, "error": str(e)}), encoding="utf-8")
        sys.exit(0)
