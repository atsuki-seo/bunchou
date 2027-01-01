#define _GNU_SOURCE
#include "cfont.h"

#include <ft2build.h>
#include FT_FREETYPE_H
#include <hb.h>
#include <hb-ft.h>
#include <hb-ot.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#if defined(_WIN32)
#define strtok_r strtok_s
#endif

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

static uint32_t sha_rotr(uint32_t x, uint32_t n) { return (x >> n) | (x << (32 - n)); }

static void sha256_transform(uint32_t state[8], const uint8_t block[64]) {
    static const uint32_t k[64] = {
        0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
        0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
        0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
        0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
        0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
        0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
        0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
        0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
    };
    uint32_t w[64];
    for (int i = 0; i < 16; i++) {
        w[i] = ((uint32_t)block[i * 4] << 24) | ((uint32_t)block[i * 4 + 1] << 16) |
               ((uint32_t)block[i * 4 + 2] << 8) | (uint32_t)block[i * 4 + 3];
    }
    for (int i = 16; i < 64; i++) {
        uint32_t s0 = sha_rotr(w[i - 15], 7) ^ sha_rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        uint32_t s1 = sha_rotr(w[i - 2], 17) ^ sha_rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    uint32_t a = state[0], b = state[1], c = state[2], d = state[3];
    uint32_t e = state[4], f = state[5], g = state[6], h = state[7];
    for (int i = 0; i < 64; i++) {
        uint32_t S1 = sha_rotr(e, 6) ^ sha_rotr(e, 11) ^ sha_rotr(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = h + S1 + ch + k[i] + w[i];
        uint32_t S0 = sha_rotr(a, 2) ^ sha_rotr(a, 13) ^ sha_rotr(a, 22);
        uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
        uint32_t t2 = S0 + maj;
        h = g; g = f; f = e; e = d + t1;
        d = c; c = b; b = a; a = t1 + t2;
    }
    state[0] += a; state[1] += b; state[2] += c; state[3] += d;
    state[4] += e; state[5] += f; state[6] += g; state[7] += h;
}

int cf_sha256_file(const char *path, char out[65]) {
    FILE *fp = fopen(path, "rb");
    if (!fp) return -1;
    uint32_t state[8] = {
        0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,
        0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19
    };
    uint8_t block[64];
    uint64_t bits = 0;
    size_t n;
    while ((n = fread(block, 1, 64, fp)) == 64) {
        sha256_transform(state, block);
        bits += 512;
    }
    bits += (uint64_t)n * 8;
    block[n++] = 0x80;
    if (n > 56) {
        while (n < 64) block[n++] = 0;
        sha256_transform(state, block);
        n = 0;
    }
    while (n < 56) block[n++] = 0;
    for (int i = 7; i >= 0; i--) block[56 + (7 - i)] = (uint8_t)(bits >> (i * 8));
    sha256_transform(state, block);
    fclose(fp);
    static const char *hex = "0123456789abcdef";
    for (int i = 0; i < 8; i++) {
        out[i * 8 + 0] = hex[(state[i] >> 28) & 0xf];
        out[i * 8 + 1] = hex[(state[i] >> 24) & 0xf];
        out[i * 8 + 2] = hex[(state[i] >> 20) & 0xf];
        out[i * 8 + 3] = hex[(state[i] >> 16) & 0xf];
        out[i * 8 + 4] = hex[(state[i] >> 12) & 0xf];
        out[i * 8 + 5] = hex[(state[i] >> 8) & 0xf];
        out[i * 8 + 6] = hex[(state[i] >> 4) & 0xf];
        out[i * 8 + 7] = hex[state[i] & 0xf];
    }
    out[64] = 0;
    return 0;
}
