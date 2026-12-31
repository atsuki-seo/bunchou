#!/usr/bin/env python3
"""Subset a font and rewrite CFF so CID equals GID.

Poppler and many browser PDF viewers treat Identity-H codes as glyph indexes.
After subsetting a CFF font, original CIDs no longer match GIDs, so the font
is rewritten to an identity charset before embedding. TrueType subsets keep
GID identity and only emit the cmap-to-GID map.
"""
import json
import sys
from fontTools.ttLib import TTFont
from fontTools import subset


def mapping_from(path: str) -> dict:
    font = TTFont(path)
    cmap = font.getBestCmap() or {}
    upem = font["head"].unitsPerEm
    glyphs = font.getGlyphSet()
    mapping = {}
    for uni, name in cmap.items():
        gid = font.getGlyphID(name)
        adv = glyphs[name].width
        mapping[str(uni)] = {"cid": gid, "w": int(round(adv * 1000 / upem))}
    return mapping


def identity_rewrite_cff(path: str) -> dict:
    font = TTFont(path)
    order = list(font.getGlyphOrder())
    rename = {old: (".notdef" if i == 0 else f"cid{i:05d}") for i, old in enumerate(order)}
    top = font["CFF "].cff.topDictIndex[0]
    charstrings = top.CharStrings
    if hasattr(charstrings, "charStrings"):
        charstrings.charStrings = {rename.get(k, k): v for k, v in charstrings.charStrings.items()}
    top.charset = [rename[n] for n in order]
    for table in font["cmap"].tables:
        table.cmap = {uni: rename.get(name, name) for uni, name in table.cmap.items()}
    if "hmtx" in font:
        font["hmtx"].metrics = {rename.get(k, k): v for k, v in font["hmtx"].metrics.items()}
    font.setGlyphOrder([rename[n] for n in order])
    font.save(path)
    return mapping_from(path)


def main() -> None:
    src, unicodes, out_font, out_map = sys.argv[1:5]
    face_index = int(sys.argv[5]) if len(sys.argv) > 5 else 0
    options = subset.Options()
    options.font_number = face_index
    options.layout_features = []
    options.glyph_names = True
    options.name_IDs = ["*"]
    options.name_legacy = True
    options.name_languages = ["*"]
    options.notdef_glyph = True
    options.notdef_outline = True
    options.recommended_glyphs = True
    font = subset.load_font(src, options)
    subsetter = subset.Subsetter(options)
    codes = []
    for part in unicodes.split(","):
        part = part.strip()
        if part.startswith("U+"):
            codes.append(int(part[2:], 16))
        elif part.startswith("GID+"):
            pass
    gids = []
    for part in unicodes.split(","):
        part = part.strip()
        if part.startswith("GID+"):
            gids.append(int(part[4:]))
    if not codes and not gids:
        codes = [0x20]
    if codes:
        subsetter.populate(unicodes=codes)
    if gids:
        subsetter.populate(gids=gids)
    subsetter.subset(font)
    subset.save_font(font, out_font, options)
    kind = "cff" if "CFF " in TTFont(out_font) else "ttf"
    mapping = identity_rewrite_cff(out_font) if kind == "cff" else mapping_from(out_font)
    with open(out_map, "w", encoding="utf-8") as f:
        json.dump({"kind": kind, "map": mapping}, f)


if __name__ == "__main__":
    main()
