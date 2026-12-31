#!/usr/bin/env python3
import json
import sys
from fontTools.ttLib import TTFont


def rec_value(rec):
    if rec is None:
        return 0
    return int(getattr(rec, "Value", rec) or 0)


def main() -> None:
    src = sys.argv[1]
    dst = sys.argv[2]
    face_index = int(sys.argv[3]) if len(sys.argv) > 3 else 0
    font = TTFont(src, fontNumber=face_index)
    upem = font["head"].unitsPerEm
    math = font["MATH"].table
    constants = {}
    for name in dir(math.MathConstants):
        if name.startswith("_"):
            continue
        val = getattr(math.MathConstants, name)
        if hasattr(val, "Value"):
            constants[name] = int(val.Value)
        elif isinstance(val, (int, float)):
            constants[name] = int(val)

    cmap = font.getBestCmap() or {}
    gid_to_uni = {}
    for uni, gname in cmap.items():
        gid_to_uni.setdefault(font.getGlyphID(gname), uni)

    italic = {}
    info = math.MathGlyphInfo
    if info and info.MathItalicsCorrectionInfo:
        cov = info.MathItalicsCorrectionInfo.Coverage.glyphs
        vals = info.MathItalicsCorrectionInfo.ItalicsCorrection
        for i, gname in enumerate(cov):
            gid = font.getGlyphID(gname)
            uni = gid_to_uni.get(gid)
            if uni is not None:
                italic[str(uni)] = rec_value(vals[i])

    variants = {}
    mv = math.MathVariants
    if mv and mv.VertGlyphCoverage:
        glyphs = mv.VertGlyphCoverage.glyphs
        construction = mv.VertGlyphConstruction
        for i, gname in enumerate(glyphs):
            gid = font.getGlyphID(gname)
            uni = gid_to_uni.get(gid)
            if uni is None:
                continue
            cons = construction[i]
            records = []
            if cons and cons.MathGlyphVariantRecord:
                for rec in cons.MathGlyphVariantRecord:
                    vg = rec.VariantGlyph
                    vgid = font.getGlyphID(vg)
                    records.append(
                        {
                            "gid": vgid,
                            "advance": int(rec.AdvanceMeasurement),
                            "uni": gid_to_uni.get(vgid),
                        }
                    )
            variants[str(uni)] = records

    out = {
        "upem": upem,
        "constants": constants,
        "italicCorrection": italic,
        "vertVariants": variants,
        "minConnectorOverlap": int(getattr(mv, "MinConnectorOverlap", 0) or 0) if mv else 0,
    }
    with open(dst, "w", encoding="utf-8") as f:
        json.dump(out, f)


if __name__ == "__main__":
    main()
