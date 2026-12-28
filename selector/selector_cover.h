/* SPDX-License-Identifier: GPL-2.0-or-later */
#pragma once
#include <stdbool.h>
#include <stddef.h>

/* Makes a 96 x 96 RGB565 cover from a PNG, JPEG or BMP, cropped to its middle
 * square. `out` holds SELECTOR_ART_BYTES. Returns 0 on success. */
int selector_cover_from_image(const unsigned char *data, size_t size, unsigned char *out);

/* The built-in cover for a tested firmware, known by its folder's name: the name
 * of a file in autorun/covers without its ending. NULL when there is none. */
const char *selector_cover_built_in(const char *name);

/* Finds a picture in `folder` named after an entry, such as "Melodee.png" next to
 * the folder "Melodee". The entry's title works too. */
bool selector_cover_beside(const char *folder, const char *id, const char *title, char *path, size_t size);
