#define _GNU_SOURCE
#include "cfont.h"

#include <ft2build.h>
#include FT_FREETYPE_H
#include <hb.h>
#include <hb-ft.h>
#include <hb-ot.h>
#include <stdlib.h>
#include <string.h>

struct CFFont {
    FT_Library library;
    FT_Face face;
    hb_font_t *hb_font;
    hb_face_t *hb_face;
};

CFFont *cf_font_open_face(const char *path, int face_index) {
    CFFont *font = calloc(1, sizeof(CFFont));
    if (!font) return NULL;
    if (FT_Init_FreeType(&font->library) != 0) {
        free(font);
        return NULL;
    }
    if (FT_New_Face(font->library, path, face_index, &font->face) != 0) {
        FT_Done_FreeType(font->library);
        free(font);
        return NULL;
    }
    font->hb_face = hb_ft_face_create(font->face, NULL);
    font->hb_font = hb_font_create(font->hb_face);
    hb_ft_font_set_funcs(font->hb_font);
    return font;
}

CFFont *cf_font_open(const char *path) {
    return cf_font_open_face(path, 0);
}

int cf_font_face_count(const char *path) {
    FT_Library library;
    if (FT_Init_FreeType(&library) != 0) return -1;
    FT_Face face;
    if (FT_New_Face(library, path, -1, &face) != 0) {
        FT_Done_FreeType(library);
        return -1;
    }
    int n = (int)face->num_faces;
    FT_Done_Face(face);
    FT_Done_FreeType(library);
    return n;
}

const char *cf_font_family_name(CFFont *font) {
    if (!font || !font->face || !font->face->family_name) return "";
    return font->face->family_name;
}

const char *cf_font_style_name(CFFont *font) {
    if (!font || !font->face || !font->face->style_name) return "";
    return font->face->style_name;
}

int cf_font_has_math(CFFont *font) {
    if (!font || !font->hb_face) return 0;
    return hb_ot_math_has_data(font->hb_face) ? 1 : 0;
}

void cf_font_close(CFFont *font) {
    if (!font) return;
    if (font->hb_font) hb_font_destroy(font->hb_font);
    if (font->hb_face) hb_face_destroy(font->hb_face);
    if (font->face) FT_Done_Face(font->face);
    if (font->library) FT_Done_FreeType(font->library);
    free(font);
}

int cf_font_units_per_em(CFFont *font) {
    return font && font->face ? (int)font->face->units_per_EM : 0;
}

int cf_font_glyph_index(CFFont *font, uint32_t scalar) {
    if (!font || !font->face) return 0;
    return (int)FT_Get_Char_Index(font->face, scalar);
}

double cf_font_advance_pt(CFFont *font, uint32_t scalar, double size_pt) {
    if (!font || !font->face) return 0;
    FT_UInt gid = FT_Get_Char_Index(font->face, scalar);
    if (FT_Load_Glyph(font->face, gid, FT_LOAD_NO_SCALE | FT_LOAD_NO_HINTING) != 0) {
        return size_pt;
    }
    double upem = (double)font->face->units_per_EM;
    if (upem <= 0) return size_pt;
    return (font->face->glyph->metrics.horiAdvance / upem) * size_pt;
}

int cf_font_glyph_count(CFFont *font) {
    return font && font->face ? (int)font->face->num_glyphs : 0;
}

int cf_font_ascender(CFFont *font) {
    return font && font->face ? (int)font->face->ascender : 0;
}

int cf_font_descender(CFFont *font) {
    return font && font->face ? (int)font->face->descender : 0;
}

int cf_font_bbox(CFFont *font, int *xmin, int *ymin, int *xmax, int *ymax) {
    if (!font || !font->face) return -1;
    if (xmin) *xmin = (int)font->face->bbox.xMin;
    if (ymin) *ymin = (int)font->face->bbox.yMin;
    if (xmax) *xmax = (int)font->face->bbox.xMax;
    if (ymax) *ymax = (int)font->face->bbox.yMax;
    return 0;
}

int cf_font_shape(CFFont *font, const char *utf8, const char *features,
                  uint32_t *glyphs, int32_t *x_advance, int32_t *x_offset,
                  int capacity) {
    if (!font || !font->hb_font || !utf8) return -1;
    hb_buffer_t *buf = hb_buffer_create();
    hb_buffer_add_utf8(buf, utf8, -1, 0, -1);
    hb_buffer_guess_segment_properties(buf);
    hb_feature_t feat[8];
    unsigned int nfeat = 0;
    if (features && features[0]) {
        char tmp[128];
        strncpy(tmp, features, sizeof(tmp) - 1);
        tmp[sizeof(tmp) - 1] = 0;
        char *save = NULL;
        for (char *tok = strtok_r(tmp, ",", &save); tok && nfeat < 8; tok = strtok_r(NULL, ",", &save)) {
            if (hb_feature_from_string(tok, -1, &feat[nfeat])) nfeat++;
        }
    }
    hb_shape(font->hb_font, buf, nfeat ? feat : NULL, nfeat);
    unsigned int count = 0;
    hb_glyph_info_t *info = hb_buffer_get_glyph_infos(buf, &count);
    hb_glyph_position_t *pos = hb_buffer_get_glyph_positions(buf, &count);
    if ((int)count > capacity) {
        hb_buffer_destroy(buf);
        return -1;
    }
    for (unsigned int i = 0; i < count; i++) {
        if (glyphs) glyphs[i] = info[i].codepoint;
        if (x_advance) x_advance[i] = pos[i].x_advance;
        if (x_offset) x_offset[i] = pos[i].x_offset;
    }
    hb_buffer_destroy(buf);
    return (int)count;
}
