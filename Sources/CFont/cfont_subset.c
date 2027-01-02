#include "cfont.h"

#include <ft2build.h>
#include FT_FREETYPE_H
#include FT_TRUETYPE_TABLES_H
#include FT_MODULE_H
#include <hb.h>
#include <hb-ot.h>
#include <hb-subset.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int write_map(const char *font_path, const char *map_path) {
    FT_Library lib;
    FT_Face face;
    if (FT_Init_FreeType(&lib) != 0) return -1;
    if (FT_New_Face(lib, font_path, 0, &face) != 0) {
        FT_Done_FreeType(lib);
        return -1;
    }
    int is_cff = FT_IS_SFNT(face) && !FT_HAS_GLYPH_NAMES(face) ? 0 : 0;
    /* CFF OpenType fonts report FT_FACE_FLAG_SFNT and often have glyph names.
       Treat a missing glyf table as CFF by asking FreeType for the CFF table. */
    unsigned long cff_len = 0;
    is_cff = FT_Load_Sfnt_Table(face, FT_MAKE_TAG('C', 'F', 'F', ' '), 0, NULL, &cff_len) == 0;

    FILE *fp = fopen(map_path, "wb");
    if (!fp) {
        FT_Done_Face(face);
        FT_Done_FreeType(lib);
        return -1;
    }
    fprintf(fp, "{\"kind\":\"%s\",\"map\":{", is_cff ? "cff" : "ttf");
    int first = 1;
    FT_ULong uni = 0;
    FT_UInt gid = 0;
    uni = FT_Get_First_Char(face, &gid);
    while (gid != 0) {
        if (FT_Load_Glyph(face, gid, FT_LOAD_NO_SCALE | FT_LOAD_NO_HINTING) == 0) {
            int w = (int)((face->glyph->metrics.horiAdvance * 1000) / (face->units_per_EM ? face->units_per_EM : 1000));
            fprintf(fp, "%s\"%lu\":{\"cid\":%u,\"w\":%d}", first ? "" : ",", (unsigned long)uni, gid, w);
            first = 0;
        }
        uni = FT_Get_Next_Char(face, uni, &gid);
    }
    fprintf(fp, "}}\n");
    fclose(fp);
    FT_Done_Face(face);
    FT_Done_FreeType(lib);
    return 0;
}

int cf_subset_font(const char *path, int face_index, const char *unicodes,
                   const char *out_font, const char *out_map) {
    if (!path || !unicodes || !out_font || !out_map) return -1;
    hb_blob_t *blob = hb_blob_create_from_file(path);
    if (!blob || hb_blob_get_length(blob) == 0) {
        if (blob) hb_blob_destroy(blob);
        return -1;
    }
    hb_face_t *face = hb_face_create(blob, (unsigned)face_index);
    hb_subset_input_t *input = hb_subset_input_create_or_fail();
    if (!input) {
        hb_face_destroy(face);
        hb_blob_destroy(blob);
        return -1;
    }
    {
        unsigned flags =
            HB_SUBSET_FLAGS_NOTDEF_OUTLINE |
            HB_SUBSET_FLAGS_GLYPH_NAMES |
            HB_SUBSET_FLAGS_NAME_LEGACY |
            HB_SUBSET_FLAGS_NO_LAYOUT_CLOSURE |
            HB_SUBSET_FLAGS_RETAIN_GIDS;
#ifdef HB_SUBSET_FLAGS_CFF_IDENTITY_CHARSET
        flags |= HB_SUBSET_FLAGS_CFF_IDENTITY_CHARSET;
#endif
        hb_subset_input_set_flags(input, flags);
    }
    hb_set_t *uset = hb_subset_input_unicode_set(input);
    hb_set_t *name_ids = hb_subset_input_set(input, HB_SUBSET_SETS_NAME_ID);
    hb_set_t *name_langs = hb_subset_input_set(input, HB_SUBSET_SETS_NAME_LANG_ID);
    hb_set_t *features = hb_subset_input_set(input, HB_SUBSET_SETS_LAYOUT_FEATURE_TAG);
    hb_set_clear(features);
    hb_set_invert(name_ids);
    hb_set_invert(name_langs);

    const char *p = unicodes;
    int any = 0;
    while (*p) {
        while (*p == ',' || *p == ' ') p++;
        if (!*p) break;
        if (p[0] == 'U' && p[1] == '+') p += 2;
        char *end = NULL;
        unsigned long cp = strtoul(p, &end, 16);
        if (end == p) break;
        hb_set_add(uset, (hb_codepoint_t)cp);
        any = 1;
        p = end;
    }
    if (!any) hb_set_add(uset, 0x20);

    hb_face_t *subset = hb_subset_or_fail(face, input);
    if (!subset) {
        hb_subset_input_destroy(input);
        hb_face_destroy(face);
        hb_blob_destroy(blob);
        return -1;
    }
    hb_blob_t *out = hb_face_reference_blob(subset);
    unsigned int len = 0;
    const char *data = hb_blob_get_data(out, &len);
    FILE *fp = fopen(out_font, "wb");
    int rc = -1;
    if (fp) {
        if (fwrite(data, 1, len, fp) == len) rc = 0;
        fclose(fp);
    }
    hb_blob_destroy(out);
    hb_face_destroy(subset);
    hb_subset_input_destroy(input);
    hb_face_destroy(face);
    hb_blob_destroy(blob);
    if (rc != 0) return -1;
    return write_map(out_font, out_map);
}
