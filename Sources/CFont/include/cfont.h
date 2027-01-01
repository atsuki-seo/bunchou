#ifndef CFONT_H
#define CFONT_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct CFFont CFFont;

CFFont *cf_font_open(const char *path);
CFFont *cf_font_open_face(const char *path, int face_index);
void cf_font_close(CFFont *font);
/* Number of faces in a font file, or -1 on failure. */
int cf_font_face_count(const char *path);
const char *cf_font_family_name(CFFont *font);
const char *cf_font_style_name(CFFont *font);
/* 1 when the face has an OpenType MATH table, else 0. */
int cf_font_has_math(CFFont *font);
int cf_font_units_per_em(CFFont *font);
int cf_font_glyph_index(CFFont *font, uint32_t scalar);
double cf_font_advance_pt(CFFont *font, uint32_t scalar, double size_pt);
int cf_font_glyph_count(CFFont *font);
int cf_font_ascender(CFFont *font);
int cf_font_descender(CFFont *font);
int cf_font_bbox(CFFont *font, int *xmin, int *ymin, int *xmax, int *ymax);
/* Shape UTF-8 with HarfBuzz. features: comma-separated, e.g. "chws" or "".
   Writes glyph ids and x advances in font units. Returns glyph count, or -1. */
int cf_font_shape(CFFont *font, const char *utf8, const char *features,
                  uint32_t *glyphs, int32_t *x_advance, int32_t *x_offset,
                  int capacity);
/* Lowercase hex SHA-256 of a file. out must hold 65 bytes. Returns 0 on success. */
int cf_sha256_file(const char *path, char out[65]);

/* Write MATH table JSON matching tools/math_table.py. Returns 0 on success. */
int cf_math_table_json(const char *path, int face_index, const char *dst_json);

/* Subset an OpenType font to the given U+XXXX,U+YYYY list. Writes font and map JSON.
   Map JSON matches tools/subset_map.py. Returns 0 on success. */
int cf_subset_font(const char *path, int face_index, const char *unicodes,
                   const char *out_font, const char *out_map);

/* First page MediaBox size in points, rounded like pdfinfo integers. Returns 0 on success. */
int cf_pdf_page_size(const char *path, int *width, int *height);

/* Extract a one-page PDF form into work_dir and write meta JSON like tools/pdf_form.py.
   Returns 0 on success. */
int cf_pdf_form_extract(const char *path, const char *meta_json, const char *work_dir);

/* Decode JPEG or PNG for PDF embedding. On success, *jpeg is 1 for JPEG passthrough
   and 0 for packed RGB. *out_data is malloc'd; caller frees with cf_free. */
int cf_image_prepare(const char *path, int *width, int *height, int *jpeg,
                     unsigned char **out_data, int *out_len);

void cf_free(void *p);

/* Absolute path of the running executable. Returns 0 on success. */
int cf_executable_path(char *out, int out_len);

#ifdef __cplusplus
}
#endif

#endif
