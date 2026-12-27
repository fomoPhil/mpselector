/* SPDX-License-Identifier: GPL-2.0-or-later */
#pragma once
#include <stdint.h>
#include "selector_logic.h"

#define SELECTOR_W 320
#define SELECTOR_H 240
#define SELECTOR_ART_SIZE 96
#define SELECTOR_ART_BYTES (SELECTOR_ART_SIZE * SELECTOR_ART_SIZE * 2)

/* Shown while dropped ZIPs are unpacked. done runs from 0 to 1. The picture
 * moves with seconds alone, so it never looks frozen while the card is busy. */
struct selector_adding {
    const char *name;
    int number, count; /* Which ZIP this is, of how many. */
    float done, seconds;
    int left; /* Seconds, or -1 while it is not known. */
};
void selector_draw_adding(uint32_t *pixels, const struct selector_adding *adding);
/* The chosen cover turns in place until its firmware shows its own picture. */
void selector_draw_opening(uint32_t *pixels, const struct selector_item *item, float seconds);
void selector_draw(uint32_t *pixels, const struct selector *menu, float position, const char *message);
int selector_changed_rows(const uint32_t *before, const uint32_t *after, unsigned *top, unsigned *bottom);
