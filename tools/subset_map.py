#!/usr/bin/env python3
"""Subset a CID-keyed OpenType/CFF font and rewrite it so CID equals GID.

Poppler and many browser PDF viewers treat Identity-H codes as glyph indexes.
After subsetting, original CIDs no longer match GIDs, so the font is rewritten
to an identity charset before embedding.
"""
import json
import sys
from fontTools.ttLib import TTFont
from fontTools import subset


def identity_rewrite(path: str) -> dict:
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


def main() -> None:
    src, unicodes, out_font, out_map = sys.argv[1:5]
    options = subset.Options()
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
    if not codes:
        codes = [0x20]
    subsetter.populate(unicodes=codes)
    subsetter.subset(font)
    subset.save_font(font, out_font, options)
    mapping = identity_rewrite(out_font)
    with open(out_map, "w", encoding="utf-8") as f:
        json.dump(mapping, f)


if __name__ == "__main__":
    main()
