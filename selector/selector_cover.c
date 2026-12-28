/* SPDX-License-Identifier: GPL-2.0-or-later */
#include "selector_cover.h"
#include "selector_draw.h"
#include <dirent.h>
#include <stdio.h>
#include <string.h>
#include <strings.h>

#define STB_IMAGE_IMPLEMENTATION
#define STB_IMAGE_STATIC
#define STBI_ONLY_PNG
#define STBI_ONLY_JPEG
#define STBI_ONLY_BMP
#define STBI_NO_STDIO
#define STBI_NO_LINEAR
#define STBI_NO_HDR
#if defined(__GNUC__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#pragma GCC diagnostic ignored "-Wunused-parameter"
#pragma GCC diagnostic ignored "-Wsign-compare"
#endif
#include "stb_image.h"
#if defined(__GNUC__)
#pragma GCC diagnostic pop
#endif

#define MAX_SIDE 4096

int selector_cover_from_image(const unsigned char *data, size_t size, unsigned char *out)
{
    int w, h, channels;
    if (size > INT_MAX || !stbi_info_from_memory(data, (int)size, &w, &h, &channels)) return -1;
    if (w < 1 || h < 1 || w > MAX_SIDE || h > MAX_SIDE) return -1;
    unsigned char *rgb = stbi_load_from_memory(data, (int)size, &w, &h, &channels, 3);
    if (!rgb) return -1;
    int side = w < h ? w : h, left = (w - side) / 2, top = (h - side) / 2;
    for (int y = 0; y < SELECTOR_ART_SIZE; ++y) {
        int y0 = top + y * side / SELECTOR_ART_SIZE, y1 = top + (y + 1) * side / SELECTOR_ART_SIZE;
        if (y1 <= y0) y1 = y0 + 1;
        for (int x = 0; x < SELECTOR_ART_SIZE; ++x) {
            int x0 = left + x * side / SELECTOR_ART_SIZE, x1 = left + (x + 1) * side / SELECTOR_ART_SIZE;
            if (x1 <= x0) x1 = x0 + 1;
            /* Average the block of source pixels this cover pixel stands for. */
            unsigned sum[3] = {0, 0, 0}, count = (unsigned)((y1 - y0) * (x1 - x0));
            for (int sy = y0; sy < y1; ++sy) {
                const unsigned char *p = rgb + ((size_t)sy * (size_t)w + (size_t)x0) * 3;
                for (int sx = x0; sx < x1; ++sx, p += 3) {
                    sum[0] += p[0];
                    sum[1] += p[1];
                    sum[2] += p[2];
                }
            }
            unsigned value = ((sum[0] / count) >> 3) << 11 | ((sum[1] / count) >> 2) << 5 | (sum[2] / count) >> 3;
            *out++ = (unsigned char)(value & 255);
            *out++ = (unsigned char)(value >> 8);
        }
    }
    stbi_image_free(rgb);
    return 0;
}

/* Names are compared by their letters and digits alone, in any case. Bytes of
 * other scripts count as letters. */
static unsigned char next_letter(const char **text)
{
    for (;; ++*text) {
        unsigned char c = (unsigned char)**text;
        if (c >= 'A' && c <= 'Z') c += 'a' - 'A';
        if (!c) return 0;
        if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c >= 128) {
            ++*text;
            return c;
        }
    }
}

static bool same_name(const char *a, const char *b)
{
    unsigned char c = next_letter(&a);
    if (!c) return false;
    while (c && c == next_letter(&b)) c = next_letter(&a);
    return !c && !next_letter(&b);
}

/* "MPC 600 S OS" and "MPC-600-S v2" are "mpc600s". "DSBoot" is not "dsb". */
static bool starts_with(const char *text, const char *key)
{
    for (; *key; ++key)
        if (next_letter(&text) != (unsigned char)*key) return false;
    return !((*text >= 'a' && *text <= 'z') || (*text >= 'A' && *text <= 'Z'));
}

const char *selector_cover_built_in(const char *name)
{
    static const struct { const char *key, *file; } covers[] = {
        {"0ddform", "0ddform"}, {"arpeggigator", "arpeggigator"}, {"beattrain", "beattrain"},
        {"cavestory", "cavestory"}, {"mpccavestory", "cavestory"}, {"dfos", "dfos"}, {"dsb", "dsb"}, {"emupler", "emupler"},
        {"epicycle", "epicycle"}, {"furnace", "furnace"}, {"mpcfurnace", "furnace"}, {"gen1recomp", "gen1recomp"},
        {"mpcgen1recomp", "gen1recomp"}, {"hdslave", "hdslaveos"}, {"hdslaveos", "hdslaveos"}, {"melodee", "melodee"},
        {"minimod", "minimod"}, {"mpc600s", "mpc600s"}, {"mpctracker", "mpctracker"}, {"mpcsampletracker", "mpctracker"},
        {"rhythmer", "rhythmeros"}, {"rhythmeros", "rhythmeros"}, {"samplos", "samplos"}, {"sampleterm", "sampleterm"},
        {"sampqol", "sampqol"}, {"sampqolos", "sampqol"}, {"tic80", "tic80"}, {"mpctic80", "tic80"}};
    for (size_t i = 0; i < sizeof covers / sizeof covers[0]; ++i)
        if (starts_with(name, covers[i].key)) return covers[i].file;
    return NULL;
}

bool selector_cover_beside(const char *folder, const char *id, const char *title, char *path, size_t size)
{
    DIR *files = opendir(folder);
    if (!files) return false;
    const char *known = selector_cover_built_in(id);
    int found = 0; /* 2 for the entry's own name, 1 for another name of the same tested firmware. */
    for (struct dirent *file; found < 2 && (file = readdir(files));) {
        const char *end = strrchr(file->d_name, '.');
        if (file->d_name[0] == '.' || !end ||
            (strcasecmp(end, ".png") && strcasecmp(end, ".jpg") && strcasecmp(end, ".jpeg") && strcasecmp(end, ".bmp"))) continue;
        char name[256];
        snprintf(name, sizeof name, "%.*s", (int)(end - file->d_name), file->d_name);
        const char *other = known ? selector_cover_built_in(name) : NULL;
        int fits = same_name(name, id) || same_name(name, title) ? 2 : other && !strcmp(other, known);
        if (fits <= found) continue;
        int length = snprintf(path, size, "%s/%s", folder, file->d_name);
        if (length > 0 && (size_t)length < size) found = fits;
    }
    closedir(files);
    return found > 0;
}
