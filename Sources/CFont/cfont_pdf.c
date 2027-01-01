#include "cfont.h"

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <zlib.h>

typedef struct {
    unsigned char *data;
    size_t len;
} Buf;

typedef struct {
    int id;
    unsigned char *dict;
    size_t dict_len;
    unsigned char *stream;
    size_t stream_len;
    int has_stream;
} Obj;

static void buf_free(Buf *b) {
    free(b->data);
    b->data = NULL;
    b->len = 0;
}

static int read_file(const char *path, Buf *out) {
    FILE *fp = fopen(path, "rb");
    if (!fp) return -1;
    if (fseek(fp, 0, SEEK_END) != 0) { fclose(fp); return -1; }
    long n = ftell(fp);
    if (n < 0) { fclose(fp); return -1; }
    rewind(fp);
    out->data = (unsigned char *)malloc((size_t)n + 1);
    if (!out->data) { fclose(fp); return -1; }
    if (fread(out->data, 1, (size_t)n, fp) != (size_t)n) {
        free(out->data);
        fclose(fp);
        return -1;
    }
    fclose(fp);
    out->data[n] = 0;
    out->len = (size_t)n;
    return 0;
}

static int inflate_bytes(const unsigned char *in, size_t in_len, Buf *out) {
    z_stream zs;
    memset(&zs, 0, sizeof(zs));
    if (inflateInit(&zs) != Z_OK) return -1;
    size_t cap = in_len * 4 + 64;
    out->data = (unsigned char *)malloc(cap);
    if (!out->data) { inflateEnd(&zs); return -1; }
    zs.next_in = (Bytef *)in;
    zs.avail_in = (uInt)in_len;
    int rc;
    do {
        if (zs.total_out >= cap) {
            cap *= 2;
            unsigned char *n = (unsigned char *)realloc(out->data, cap);
            if (!n) { free(out->data); inflateEnd(&zs); return -1; }
            out->data = n;
        }
        zs.next_out = out->data + zs.total_out;
        zs.avail_out = (uInt)(cap - zs.total_out);
        rc = inflate(&zs, Z_NO_FLUSH);
    } while (rc == Z_OK);
    if (rc != Z_STREAM_END) {
        free(out->data);
        inflateEnd(&zs);
        return -1;
    }
    out->len = zs.total_out;
    inflateEnd(&zs);
    return 0;
}

static const unsigned char *find_bytes(const unsigned char *hay, size_t hay_len,
                                       const char *needle, size_t from) {
    size_t nlen = strlen(needle);
    if (nlen == 0 || from >= hay_len) return NULL;
    for (size_t i = from; i + nlen <= hay_len; i++) {
        if (memcmp(hay + i, needle, nlen) == 0) return hay + i;
    }
    return NULL;
}

static int parse_int_at(const unsigned char *p, const unsigned char *end, int *out) {
    while (p < end && isspace(*p)) p++;
    if (p >= end || !isdigit(*p)) return -1;
    int v = 0;
    while (p < end && isdigit(*p)) {
        v = v * 10 + (*p - '0');
        p++;
    }
    *out = v;
    return 0;
}

static int parse_length(const unsigned char *dict, size_t dict_len, size_t *out) {
    size_t from = 0;
    while (from < dict_len) {
        const unsigned char *p = find_bytes(dict, dict_len, "/Length", from);
        if (!p) return -1;
        size_t at = (size_t)(p - dict);
        if (at + 7 < dict_len && isdigit(dict[at + 7])) {
            from = at + 7;
            continue;
        }
        int v = 0;
        if (parse_int_at(p + 7, dict + dict_len, &v) != 0 || v < 0) return -1;
        *out = (size_t)v;
        return 0;
    }
    return -1;
}

static int strip_filter_length(const unsigned char *in, size_t in_len,
                               unsigned char **out, size_t *out_len) {
    unsigned char *buf = (unsigned char *)malloc(in_len + 1);
    if (!buf) return -1;
    size_t n = 0;
    size_t i = 0;
    while (i < in_len) {
        if (in[i] == '/' && i + 7 <= in_len && memcmp(in + i, "/Filter", 7) == 0 &&
            (i + 7 == in_len || !isalnum(in[i + 7]))) {
            i += 7;
            while (i < in_len && isspace(in[i])) i++;
            if (i < in_len && in[i] == '[') {
                while (i < in_len && in[i] != ']') i++;
                if (i < in_len) i++;
            } else if (i < in_len && in[i] == '/') {
                i++;
                while (i < in_len && !isspace(in[i]) && in[i] != '/' && in[i] != '>' && in[i] != ']') i++;
            }
            continue;
        }
        if (in[i] == '/' && i + 7 <= in_len && memcmp(in + i, "/Length", 7) == 0 &&
            (i + 7 == in_len || !isdigit(in[i + 7]))) {
            i += 7;
            while (i < in_len && isspace(in[i])) i++;
            while (i < in_len && isdigit(in[i])) i++;
            while (i < in_len && isspace(in[i])) i++;
            if (i < in_len && in[i] == '0') {
                size_t j = i + 1;
                while (j < in_len && isspace(in[j])) j++;
                if (j < in_len && in[j] == 'R') i = j + 1;
            }
            continue;
        }
        buf[n++] = in[i++];
    }
    buf[n] = 0;
    *out = buf;
    *out_len = n;
    return 0;
}

static int split_stream(const unsigned char *obj, size_t obj_len,
                        unsigned char **dict, size_t *dict_len,
                        unsigned char **stream, size_t *stream_len,
                        int *has_stream) {
    const unsigned char *s = find_bytes(obj, obj_len, "stream", 0);
    if (!s) {
        *dict = (unsigned char *)malloc(obj_len + 1);
        if (!*dict) return -1;
        memcpy(*dict, obj, obj_len);
        (*dict)[obj_len] = 0;
        *dict_len = obj_len;
        *stream = NULL;
        *stream_len = 0;
        *has_stream = 0;
        return 0;
    }
    size_t dlen = (size_t)(s - obj);
    while (dlen > 0 && (obj[dlen - 1] == '\n' || obj[dlen - 1] == '\r' || obj[dlen - 1] == ' ')) dlen--;
    const unsigned char *body = s + 6;
    if (body < obj + obj_len && body[0] == '\r') body++;
    if (body < obj + obj_len && body[0] == '\n') body++;
    size_t slen = 0;
    if (parse_length(obj, dlen, &slen) == 0) {
        if (body + slen > obj + obj_len) return -1;
    } else {
        const unsigned char *end = find_bytes(obj, obj_len, "endstream", (size_t)(body - obj));
        if (!end) return -1;
        slen = (size_t)(end - body);
        if (slen >= 2 && body[slen - 2] == '\r' && body[slen - 1] == '\n') slen -= 2;
        else if (slen >= 1 && (body[slen - 1] == '\n' || body[slen - 1] == '\r')) slen -= 1;
    }

    unsigned char *decoded = NULL;
    size_t decoded_len = slen;
    int flate = find_bytes(obj, dlen, "/FlateDecode", 0) != NULL;
    if (flate) {
        Buf inf = {0};
        if (inflate_bytes(body, slen, &inf) != 0) return -1;
        decoded = inf.data;
        decoded_len = inf.len;
    } else {
        decoded = (unsigned char *)malloc(slen + 1);
        if (!decoded) return -1;
        memcpy(decoded, body, slen);
        decoded[slen] = 0;
    }

    unsigned char *dd = NULL;
    size_t dd_len = 0;
    if (strip_filter_length(obj, dlen, &dd, &dd_len) != 0) { free(decoded); return -1; }
    *dict = dd;
    *dict_len = dd_len;
    *stream = decoded;
    *stream_len = decoded_len;
    *has_stream = 1;
    return 0;
}

static int add_obj(Obj **objs, int *nobj, int *cap, int id,
                   unsigned char *dict, size_t dict_len,
                   unsigned char *stream, size_t stream_len, int has_stream) {
    for (int i = 0; i < *nobj; i++) {
        if ((*objs)[i].id == id) {
            free((*objs)[i].dict);
            free((*objs)[i].stream);
            (*objs)[i].dict = dict;
            (*objs)[i].dict_len = dict_len;
            (*objs)[i].stream = stream;
            (*objs)[i].stream_len = stream_len;
            (*objs)[i].has_stream = has_stream;
            return 0;
        }
    }
    if (*nobj >= *cap) {
        int ncap = *cap ? *cap * 2 : 32;
        Obj *n = (Obj *)realloc(*objs, (size_t)ncap * sizeof(Obj));
        if (!n) return -1;
        *objs = n;
        *cap = ncap;
    }
    (*objs)[*nobj].id = id;
    (*objs)[*nobj].dict = dict;
    (*objs)[*nobj].dict_len = dict_len;
    (*objs)[*nobj].stream = stream;
    (*objs)[*nobj].stream_len = stream_len;
    (*objs)[*nobj].has_stream = has_stream;
    (*nobj)++;
    return 0;
}

static Obj *find_obj(Obj *objs, int nobj, int id) {
    for (int i = 0; i < nobj; i++) if (objs[i].id == id) return &objs[i];
    return NULL;
}

static int load_pdf(const char *path, Obj **out_objs, int *out_n) {
    Buf file = {0};
    if (read_file(path, &file) != 0) return -1;
    Obj *objs = NULL;
    int nobj = 0, cap = 0;

    size_t pos = 0;
    while (pos < file.len) {
        const unsigned char *m = find_bytes(file.data, file.len, " obj", pos);
        if (!m) break;
        /* back up over generation and id */
        const unsigned char *p = m;
        while (p > file.data && isspace(p[-1])) p--;
        const unsigned char *gen_end = p;
        while (p > file.data && isdigit(p[-1])) p--;
        const unsigned char *gen_start = p;
        while (p > file.data && isspace(p[-1])) p--;
        const unsigned char *id_end = p;
        while (p > file.data && isdigit(p[-1])) p--;
        if (p == id_end || gen_start == gen_end) { pos = (size_t)(m - file.data) + 4; continue; }
        int id = atoi((const char *)p);
        const unsigned char *body = m + 4;
        const unsigned char *endobj = find_bytes(file.data, file.len, "endobj", (size_t)(body - file.data));
        if (!endobj) break;
        size_t blen = (size_t)(endobj - body);
        while (blen > 0 && isspace(body[blen - 1])) blen--;
        unsigned char *dict = NULL, *stream = NULL;
        size_t dict_len = 0, stream_len = 0;
        int has_stream = 0;
        if (split_stream(body, blen, &dict, &dict_len, &stream, &stream_len, &has_stream) != 0) {
            buf_free(&file);
            return -1;
        }
        if (add_obj(&objs, &nobj, &cap, id, dict, dict_len, stream, stream_len, has_stream) != 0) {
            buf_free(&file);
            return -1;
        }

        /* Expand object streams. */
        if (has_stream && dict && find_bytes(dict, dict_len, "/ObjStm", 0)) {
            int n = 0, first = 0;
            const unsigned char *np = find_bytes(dict, dict_len, "/N", 0);
            const unsigned char *fp = find_bytes(dict, dict_len, "/First", 0);
            if (np) parse_int_at(np + 2, dict + dict_len, &n);
            if (fp) parse_int_at(fp + 6, dict + dict_len, &first);
            if (n > 0 && first > 0 && stream && (size_t)first <= stream_len) {
                int *ids = (int *)calloc((size_t)n, sizeof(int));
                int *offs = (int *)calloc((size_t)n, sizeof(int));
                const unsigned char *hp = stream;
                const unsigned char *hend = stream + first;
                int ok = 1;
                for (int i = 0; i < n; i++) {
                    if (parse_int_at(hp, hend, &ids[i]) != 0) { ok = 0; break; }
                    while (hp < hend && isspace(*hp)) hp++;
                    while (hp < hend && isdigit(*hp)) hp++;
                    if (parse_int_at(hp, hend, &offs[i]) != 0) { ok = 0; break; }
                    while (hp < hend && isspace(*hp)) hp++;
                    while (hp < hend && isdigit(*hp)) hp++;
                }
                if (ok) {
                    for (int i = 0; i < n; i++) {
                        int start = first + offs[i];
                        int stop = (i + 1 < n) ? first + offs[i + 1] : (int)stream_len;
                        if (start < 0 || stop < start || (size_t)stop > stream_len) continue;
                        unsigned char *idict = NULL, *istream = NULL;
                        size_t idl = 0, isl = 0;
                        int ihs = 0;
                        if (split_stream(stream + start, (size_t)(stop - start), &idict, &idl, &istream, &isl, &ihs) == 0) {
                            add_obj(&objs, &nobj, &cap, ids[i], idict, idl, istream, isl, ihs);
                        }
                    }
                }
                free(ids);
                free(offs);
            }
        }
        pos = (size_t)(endobj - file.data) + 6;
    }
    buf_free(&file);
    *out_objs = objs;
    *out_n = nobj;
    return nobj > 0 ? 0 : -1;
}

static void free_objs(Obj *objs, int nobj) {
    for (int i = 0; i < nobj; i++) {
        free(objs[i].dict);
        free(objs[i].stream);
    }
    free(objs);
}

static int media_box(Obj *page, double box[4]) {
    const unsigned char *m = find_bytes(page->dict, page->dict_len, "/MediaBox", 0);
    if (!m) return -1;
    const unsigned char *lb = find_bytes(m, page->dict_len - (size_t)(m - page->dict), "[", 0);
    if (!lb) return -1;
    if (sscanf((const char *)lb, "[ %lf %lf %lf %lf ]", &box[0], &box[1], &box[2], &box[3]) != 4) return -1;
    return 0;
}

int cf_pdf_page_size(const char *path, int *width, int *height) {
    Obj *objs = NULL;
    int nobj = 0;
    if (load_pdf(path, &objs, &nobj) != 0) return -1;
    int rc = -1;
    for (int i = 0; i < nobj; i++) {
        unsigned char *compact = objs[i].dict;
        if (!compact) continue;
        if (find_bytes(compact, objs[i].dict_len, "/Type /Page", 0) ||
            find_bytes(compact, objs[i].dict_len, "/Type/Page", 0)) {
            if (find_bytes(compact, objs[i].dict_len, "/Type /Pages", 0) ||
                find_bytes(compact, objs[i].dict_len, "/Type/Pages", 0)) continue;
            double box[4];
            if (media_box(&objs[i], box) == 0) {
                if (width) *width = (int)((box[2] - box[0]) + 0.5);
                if (height) *height = (int)((box[3] - box[1]) + 0.5);
                rc = 0;
                break;
            }
        }
    }
    free_objs(objs, nobj);
    return rc;
}

static void collect_refs(Obj *objs, int nobj, int oid, int *seen, int *needed, int *nneeded) {
    if (oid <= 0 || seen[oid]) return;
    Obj *o = find_obj(objs, nobj, oid);
    if (!o) return;
    seen[oid] = 1;
    const unsigned char *p = o->dict;
    const unsigned char *end = o->dict + o->dict_len;
    while (p < end) {
        if (isdigit(*p)) {
            int ref = 0;
            const unsigned char *q = p;
            while (q < end && isdigit(*q)) { ref = ref * 10 + (*q - '0'); q++; }
            const unsigned char *r = q;
            while (r < end && isspace(*r)) r++;
            if (r < end && *r == '0') {
                r++;
                while (r < end && isspace(*r)) r++;
                if (r < end && *r == 'R') {
                    collect_refs(objs, nobj, ref, seen, needed, nneeded);
                    p = r + 1;
                    continue;
                }
            }
        }
        p++;
    }
    needed[(*nneeded)++] = oid;
}

static void json_escape_write(FILE *fp, const unsigned char *s, size_t n) {
    fputc('"', fp);
    for (size_t i = 0; i < n; i++) {
        unsigned char c = s[i];
        if (c == '"' || c == '\\') { fputc('\\', fp); fputc(c, fp); }
        else if (c == '\n') fputs("\\n", fp);
        else if (c == '\r') fputs("\\r", fp);
        else if (c < 0x20) fprintf(fp, "\\u%04x", c);
        else fputc(c, fp);
    }
    fputc('"', fp);
}

int cf_pdf_form_extract(const char *path, const char *meta_json, const char *work_dir) {
    Obj *objs = NULL;
    int nobj = 0;
    if (load_pdf(path, &objs, &nobj) != 0) return -1;
    Obj *page = NULL;
    for (int i = 0; i < nobj; i++) {
        if ((find_bytes(objs[i].dict, objs[i].dict_len, "/Type /Page", 0) ||
             find_bytes(objs[i].dict, objs[i].dict_len, "/Type/Page", 0)) &&
            !find_bytes(objs[i].dict, objs[i].dict_len, "/Type /Pages", 0) &&
            !find_bytes(objs[i].dict, objs[i].dict_len, "/Type/Pages", 0)) {
            page = &objs[i];
            break;
        }
    }
    if (!page) { free_objs(objs, nobj); return -1; }
    double box[4];
    if (media_box(page, box) != 0) { free_objs(objs, nobj); return -1; }

    int max_id = 0;
    for (int i = 0; i < nobj; i++) if (objs[i].id > max_id) max_id = objs[i].id;
    int *seen = (int *)calloc((size_t)max_id + 1, sizeof(int));
    int *needed = (int *)calloc((size_t)max_id + 1, sizeof(int));
    int nneeded = 0;
    if (!seen || !needed) { free(seen); free(needed); free_objs(objs, nobj); return -1; }

    int contents[16];
    int ncontents = 0;
    const unsigned char *cp = find_bytes(page->dict, page->dict_len, "/Contents", 0);
    if (cp) {
        const unsigned char *p = cp + 9;
        const unsigned char *end = page->dict + page->dict_len;
        while (p < end && ncontents < 16) {
            while (p < end && !isdigit(*p) && *p != '[' && *p != '/') p++;
            if (p < end && *p == '/') break;
            if (p < end && isdigit(*p)) {
                int v = 0;
                while (p < end && isdigit(*p)) { v = v * 10 + (*p - '0'); p++; }
                contents[ncontents++] = v;
                while (p < end && !isdigit(*p) && *p != ']' && *p != '/') p++;
                if (p < end && (*p == ']' || *p == '/')) break;
            } else break;
        }
    }

    char resources_inline[4096];
    resources_inline[0] = 0;
    const unsigned char *rp = find_bytes(page->dict, page->dict_len, "/Resources", 0);
    if (rp) {
        const unsigned char *p = rp + 10;
        const unsigned char *end = page->dict + page->dict_len;
        while (p < end && isspace(*p)) p++;
        if (p < end && isdigit(*p)) {
            int rid = atoi((const char *)p);
            collect_refs(objs, nobj, rid, seen, needed, &nneeded);
            snprintf(resources_inline, sizeof(resources_inline), "%d 0 R", rid);
        } else if (p < end && p[0] == '<' && p[1] == '<') {
            const unsigned char *start = p;
            int depth = 0;
            while (p + 1 < end) {
                if (p[0] == '<' && p[1] == '<') { depth++; p += 2; continue; }
                if (p[0] == '>' && p[1] == '>') { depth--; p += 2; if (depth == 0) break; continue; }
                p++;
            }
            size_t rlen = (size_t)(p - start);
            if (rlen >= sizeof(resources_inline)) rlen = sizeof(resources_inline) - 1;
            memcpy(resources_inline, start, rlen);
            resources_inline[rlen] = 0;
            /* collect refs inside inline resources */
            const unsigned char *q = start;
            while (q < start + rlen) {
                if (isdigit(*q)) {
                    int ref = atoi((const char *)q);
                    const unsigned char *r = q;
                    while (r < start + rlen && isdigit(*r)) r++;
                    while (r < start + rlen && isspace(*r)) r++;
                    if (r < start + rlen && *r == '0') {
                        collect_refs(objs, nobj, ref, seen, needed, &nneeded);
                    }
                    q = r;
                } else q++;
            }
        }
    }

    /* write content */
    char content_path[1024];
    snprintf(content_path, sizeof(content_path), "%s/content.bin", work_dir);
    FILE *cf = fopen(content_path, "wb");
    if (!cf) { free(seen); free(needed); free_objs(objs, nobj); return -1; }
    for (int i = 0; i < ncontents; i++) {
        Obj *c = find_obj(objs, nobj, contents[i]);
        if (c && c->has_stream) {
            fwrite(c->stream, 1, c->stream_len, cf);
            fputc('\n', cf);
        }
    }
    fclose(cf);

    FILE *mf = fopen(meta_json, "wb");
    if (!mf) { free(seen); free(needed); free_objs(objs, nobj); return -1; }
    fprintf(mf, "{\"ok\":true,\"bbox\":[%.4f,%.4f,%.4f,%.4f],\"width\":%.4f,\"height\":%.4f,",
            box[0], box[1], box[2], box[3], box[2] - box[0], box[3] - box[1]);
    fprintf(mf, "\"content\":");
    json_escape_write(mf, (unsigned char *)content_path, strlen(content_path));
    fprintf(mf, ",\"resourcesInline\":");
    if (resources_inline[0]) json_escape_write(mf, (unsigned char *)resources_inline, strlen(resources_inline));
    else fputs("null", mf);
    fprintf(mf, ",\"objects\":[");
    for (int i = 0; i < nneeded; i++) {
        Obj *o = find_obj(objs, nobj, needed[i]);
        if (!o) continue;
        if (i) fputc(',', mf);
        fprintf(mf, "{\"id\":%d,\"dict\":", o->id);
        json_escape_write(mf, o->dict, o->dict_len);
        if (o->has_stream) {
            char sp[1024];
            snprintf(sp, sizeof(sp), "%s/obj-%d.bin", work_dir, o->id);
            FILE *sf = fopen(sp, "wb");
            if (sf) { fwrite(o->stream, 1, o->stream_len, sf); fclose(sf); }
            fprintf(mf, ",\"stream\":");
            json_escape_write(mf, (unsigned char *)sp, strlen(sp));
        }
        fputc('}', mf);
    }
    fprintf(mf, "]}\n");
    fclose(mf);
    free(seen);
    free(needed);
    free_objs(objs, nobj);
    return 0;
}
