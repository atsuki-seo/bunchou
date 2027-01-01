#include "cfont.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <zlib.h>

void cf_free(void *p) { free(p); }

static int read_all(const char *path, unsigned char **data, size_t *len) {
    FILE *fp = fopen(path, "rb");
    if (!fp) return -1;
    if (fseek(fp, 0, SEEK_END) != 0) { fclose(fp); return -1; }
    long n = ftell(fp);
    if (n < 0) { fclose(fp); return -1; }
    rewind(fp);
    *data = (unsigned char *)malloc((size_t)n);
    if (!*data) { fclose(fp); return -1; }
    if (fread(*data, 1, (size_t)n, fp) != (size_t)n) {
        free(*data);
        fclose(fp);
        return -1;
    }
    fclose(fp);
    *len = (size_t)n;
    return 0;
}

static int jpeg_size(const unsigned char *data, size_t len, int *w, int *h) {
    size_t i = 2;
    while (i + 8 < len) {
        if (data[i] != 0xFF) { i++; continue; }
        unsigned char marker = data[i + 1];
        if (marker == 0xD8 || marker == 0xD9) { i += 2; continue; }
        int seglen = (data[i + 2] << 8) | data[i + 3];
        if (marker == 0xC0 || marker == 0xC1 || marker == 0xC2) {
            *h = (data[i + 5] << 8) | data[i + 6];
            *w = (data[i + 7] << 8) | data[i + 8];
            return (*w > 0 && *h > 0) ? 0 : -1;
        }
        i += 2 + (seglen > 0 ? seglen : 0);
    }
    return -1;
}

static unsigned char paeth(int a, int b, int c) {
    int p = a + b - c;
    int pa = abs(p - a), pb = abs(p - b), pc = abs(p - c);
    if (pa <= pb && pa <= pc) return (unsigned char)a;
    if (pb <= pc) return (unsigned char)b;
    return (unsigned char)c;
}

static int png_decode_rgb(const unsigned char *data, size_t len,
                          int *w, int *h, unsigned char **rgb, int *rgb_len) {
    if (len < 24) return -1;
    size_t pos = 8;
    int width = 0, height = 0, bit = 0, color = 0, inter = 0;
    unsigned char *idat = NULL;
    size_t idat_len = 0;
    while (pos + 8 <= len) {
        unsigned int ln = ((unsigned)data[pos] << 24) | ((unsigned)data[pos + 1] << 16) |
                          ((unsigned)data[pos + 2] << 8) | (unsigned)data[pos + 3];
        const unsigned char *tag = data + pos + 4;
        const unsigned char *chunk = data + pos + 8;
        if (pos + 12 + ln > len) { free(idat); return -1; }
        if (memcmp(tag, "IHDR", 4) == 0) {
            width = (chunk[0] << 24) | (chunk[1] << 16) | (chunk[2] << 8) | chunk[3];
            height = (chunk[4] << 24) | (chunk[5] << 16) | (chunk[6] << 8) | chunk[7];
            bit = chunk[8];
            color = chunk[9];
            inter = chunk[12];
            if (bit != 8 || inter != 0 || (color != 2 && color != 6)) { free(idat); return -1; }
        } else if (memcmp(tag, "IDAT", 4) == 0) {
            unsigned char *n = (unsigned char *)realloc(idat, idat_len + ln);
            if (!n) { free(idat); return -1; }
            idat = n;
            memcpy(idat + idat_len, chunk, ln);
            idat_len += ln;
        } else if (memcmp(tag, "IEND", 4) == 0) {
            break;
        }
        pos += 12 + ln;
    }
    if (!idat || width <= 0 || height <= 0) { free(idat); return -1; }
    uLongf raw_len = (uLongf)height * (1 + width * (color == 2 ? 3 : 4));
    unsigned char *raw = (unsigned char *)malloc(raw_len);
    if (!raw) { free(idat); return -1; }
    if (uncompress(raw, &raw_len, idat, (uLong)idat_len) != Z_OK) {
        free(idat); free(raw); return -1;
    }
    free(idat);
    int bpp = color == 2 ? 3 : 4;
    int stride = width * bpp;
    unsigned char *prev = (unsigned char *)calloc((size_t)stride, 1);
    unsigned char *row = (unsigned char *)malloc((size_t)stride);
    unsigned char *out = (unsigned char *)malloc((size_t)width * height * 3);
    if (!prev || !row || !out) {
        free(prev); free(row); free(out); free(raw); return -1;
    }
    size_t ip = 0;
    for (int y = 0; y < height; y++) {
        unsigned char filter = raw[ip++];
        memcpy(row, raw + ip, (size_t)stride);
        ip += (size_t)stride;
        for (int x = 0; x < stride; x++) {
            int left = x >= bpp ? row[x - bpp] : 0;
            int up = prev[x];
            int ul = x >= bpp ? prev[x - bpp] : 0;
            if (filter == 1) row[x] = (unsigned char)((row[x] + left) & 255);
            else if (filter == 2) row[x] = (unsigned char)((row[x] + up) & 255);
            else if (filter == 3) row[x] = (unsigned char)((row[x] + ((left + up) / 2)) & 255);
            else if (filter == 4) row[x] = (unsigned char)((row[x] + paeth(left, up, ul)) & 255);
        }
        for (int x = 0; x < width; x++) {
            out[(y * width + x) * 3 + 0] = row[x * bpp + 0];
            out[(y * width + x) * 3 + 1] = row[x * bpp + 1];
            out[(y * width + x) * 3 + 2] = row[x * bpp + 2];
        }
        memcpy(prev, row, (size_t)stride);
    }
    free(prev); free(row); free(raw);
    *w = width; *h = height; *rgb = out; *rgb_len = width * height * 3;
    return 0;
}

int cf_image_prepare(const char *path, int *width, int *height, int *jpeg,
                     unsigned char **out_data, int *out_len) {
    unsigned char *data = NULL;
    size_t len = 0;
    if (read_all(path, &data, &len) != 0) return -1;
    if (len >= 3 && data[0] == 0xFF && data[1] == 0xD8 && data[2] == 0xFF) {
        int w = 0, h = 0;
        if (jpeg_size(data, len, &w, &h) != 0) { free(data); return -1; }
        *width = w; *height = h; *jpeg = 1; *out_data = data; *out_len = (int)len;
        return 0;
    }
    if (len >= 8 && memcmp(data, "\x89PNG\r\n\x1a\n", 8) == 0) {
        unsigned char *rgb = NULL;
        int w = 0, h = 0, n = 0;
        int rc = png_decode_rgb(data, len, &w, &h, &rgb, &n);
        free(data);
        if (rc != 0) return -1;
        *width = w; *height = h; *jpeg = 0; *out_data = rgb; *out_len = n;
        return 0;
    }
    free(data);
    return -1;
}
