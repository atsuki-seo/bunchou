#include "cfont.h"

#include <stdint.h>
#include <ft2build.h>
#include FT_FREETYPE_H
#include <hb.h>
#include <hb-ft.h>
#include <hb-ot.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static const char *kMathNames[] = {
    "ScriptPercentScaleDown", "ScriptScriptPercentScaleDown",
    "DelimitedSubFormulaMinHeight", "DisplayOperatorMinHeight", "MathLeading",
    "AxisHeight", "AccentBaseHeight", "FlattenedAccentBaseHeight",
    "SubscriptShiftDown", "SubscriptTopMax", "SubscriptBaselineDropMin",
    "SuperscriptShiftUp", "SuperscriptShiftUpCramped", "SuperscriptBottomMin",
    "SuperscriptBaselineDropMax", "SubSuperscriptGapMin",
    "SuperscriptBottomMaxWithSubscript", "SpaceAfterScript",
    "UpperLimitGapMin", "UpperLimitBaselineRiseMin", "LowerLimitGapMin",
    "LowerLimitBaselineDropMin", "StackTopShiftUp", "StackTopDisplayStyleShiftUp",
    "StackBottomShiftDown", "StackBottomDisplayStyleShiftDown", "StackGapMin",
    "StackDisplayStyleGapMin", "StretchStackTopShiftUp",
    "StretchStackBottomShiftDown", "StretchStackGapAboveMin",
    "StretchStackGapBelowMin", "FractionNumeratorShiftUp",
    "FractionNumeratorDisplayStyleShiftUp", "FractionDenominatorShiftDown",
    "FractionDenominatorDisplayStyleShiftDown", "FractionNumeratorGapMin",
    "FractionNumDisplayStyleGapMin", "FractionRuleThickness",
    "FractionDenominatorGapMin", "FractionDenomDisplayStyleGapMin",
    "SkewedFractionHorizontalGap", "SkewedFractionVerticalGap",
    "OverbarVerticalGap", "OverbarRuleThickness", "OverbarExtraAscender",
    "UnderbarVerticalGap", "UnderbarRuleThickness", "UnderbarExtraDescender",
    "RadicalVerticalGap", "RadicalDisplayStyleVerticalGap",
    "RadicalRuleThickness", "RadicalExtraAscender", "RadicalKernBeforeDegree",
    "RadicalKernAfterDegree", "RadicalDegreeBottomRaisePercent",
};

int cf_math_table_json(const char *path, int face_index, const char *dst_json) {
    if (!path || !dst_json) return -1;
    FT_Library lib;
    FT_Face face;
    if (FT_Init_FreeType(&lib) != 0) return -1;
    if (FT_New_Face(lib, path, face_index, &face) != 0) {
        FT_Done_FreeType(lib);
        return -1;
    }
    hb_blob_t *blob = hb_blob_create_from_file(path);
    hb_face_t *hb_face = hb_face_create(blob, (unsigned)face_index);
    hb_font_t *hb_font = hb_font_create(hb_face);
    hb_font_set_scale(hb_font, (int)face->units_per_EM, (int)face->units_per_EM);
    if (!hb_ot_math_has_data(hb_face)) {
        hb_font_destroy(hb_font);
        hb_face_destroy(hb_face);
        hb_blob_destroy(blob);
        FT_Done_Face(face);
        FT_Done_FreeType(lib);
        return -1;
    }

    FILE *fp = fopen(dst_json, "wb");
    if (!fp) {
        hb_font_destroy(hb_font);
        hb_face_destroy(hb_face);
        hb_blob_destroy(blob);
        FT_Done_Face(face);
        FT_Done_FreeType(lib);
        return -1;
    }

    fprintf(fp, "{\"upem\":%ld,\"constants\":{", (long)face->units_per_EM);
    for (int i = 0; i < 56; i++) {
        int v = (int)hb_ot_math_get_constant(hb_font, (hb_ot_math_constant_t)i);
        fprintf(fp, "%s\"%s\":%d", i ? "," : "", kMathNames[i], v);
    }
    fprintf(fp, "},\"italicCorrection\":{");
    int first = 1;
    for (uint32_t uni = 0; uni < 0x110000; uni++) {
        hb_codepoint_t gid = 0;
        if (!hb_font_get_nominal_glyph(hb_font, uni, &gid) || gid == 0) continue;
        int ital = (int)hb_ot_math_get_glyph_italics_correction(hb_font, gid);
        if (ital == 0) continue;
        fprintf(fp, "%s\"%u\":%d", first ? "" : ",", uni, ital);
        first = 0;
    }
    unsigned glyph_count = hb_face_get_glyph_count(hb_face);
    uint32_t *gid_to_uni = (uint32_t *)calloc(glyph_count ? glyph_count : 1, sizeof(uint32_t));
    unsigned char *gid_has_uni = (unsigned char *)calloc(glyph_count ? glyph_count : 1, 1);
    if (!gid_to_uni || !gid_has_uni) {
        free(gid_to_uni);
        free(gid_has_uni);
        fclose(fp);
        hb_font_destroy(hb_font);
        hb_face_destroy(hb_face);
        hb_blob_destroy(blob);
        FT_Done_Face(face);
        FT_Done_FreeType(lib);
        return -1;
    }
    for (uint32_t uni = 0; uni < 0x110000; uni++) {
        hb_codepoint_t gid = 0;
        if (!hb_font_get_nominal_glyph(hb_font, uni, &gid) || gid == 0 || gid >= glyph_count) continue;
        if (!gid_has_uni[gid]) {
            gid_to_uni[gid] = uni;
            gid_has_uni[gid] = 1;
        }
    }
    fprintf(fp, "},\"vertVariants\":{");
    first = 1;
    for (uint32_t uni = 0; uni < 0x110000; uni++) {
        hb_codepoint_t gid = 0;
        if (!hb_font_get_nominal_glyph(hb_font, uni, &gid) || gid == 0) continue;
        hb_ot_math_glyph_variant_t vars[64];
        unsigned int n = 64;
        hb_ot_math_get_glyph_variants(hb_font, gid, HB_DIRECTION_TTB, 0, &n, vars);
        if (n == 0) continue;
        fprintf(fp, "%s\"%u\":[", first ? "" : ",", uni);
        for (unsigned int i = 0; i < n; i++) {
            hb_codepoint_t vgid = vars[i].glyph;
            fprintf(fp, "%s{\"gid\":%u,\"advance\":%d,\"uni\":", i ? "," : "", vgid, (int)vars[i].advance);
            if (vgid < glyph_count && gid_has_uni[vgid]) fprintf(fp, "%u}", gid_to_uni[vgid]);
            else fprintf(fp, "null}");
        }
        fprintf(fp, "]");
        first = 0;
    }
    free(gid_to_uni);
    free(gid_has_uni);
    fprintf(fp, "},\"minConnectorOverlap\":%d}\n",
            (int)hb_ot_math_get_min_connector_overlap(hb_font, HB_DIRECTION_TTB));
    fclose(fp);

    hb_font_destroy(hb_font);
    hb_face_destroy(hb_face);
    hb_blob_destroy(blob);
    FT_Done_Face(face);
    FT_Done_FreeType(lib);
    return 0;
}
