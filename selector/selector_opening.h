/* SPDX-License-Identifier: GPL-2.0-or-later */
#pragma once
#include <stdint.h>

/* A picture that stays on the panel, and keeps moving, while another program
 * starts. That program takes the panel as if nobody else had it. */
int opening_screen_open(void);
/* Rows [top, bottom) of a 320x240 XRGB8888 picture. */
void opening_screen_draw(const uint32_t *pixels, unsigned top, unsigned bottom);
/* Sends what was drawn while the panel is ours. Returns 1 once the other
 * program has shown its own picture for a few seconds, and 0 until then. */
int opening_screen_show(int64_t now);
void opening_screen_close(void);
/* Leaves the picture this process shows on the panel after it exits. */
int opening_screen_keep(void);
