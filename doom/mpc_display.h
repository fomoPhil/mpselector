/* MPC Sample direct DRM display. Caller must stop ac50 before opening. */
#pragma once
#include <stdint.h>

int mpc_display_open(void);
int mpc_display_open_rgb565(void);
/* Present a 320x200 XRGB8888 Doom frame as 320x240, correcting its 4:3 aspect. */
int mpc_display_frame(const uint32_t *pixels);
/* Present native 320x240 XRGB8888 pixels without scaling. */
int mpc_display_native_frame(const uint32_t *pixels);
/* Present full-width rows [top, bottom) from a native 320x240 frame. */
int mpc_display_native_rows(const uint32_t *pixels, unsigned top, unsigned bottom);
/* Send changed pixels from a native 320x240 RGB565 frame. When priority_rows
 * is between 1 and 239, send changes in those top rows before the rest.
 * Returns the area sent, zero for an identical frame, or -1 on failure. */
int mpc_display_rgb565_frame(const uint16_t *pixels, unsigned priority_rows);
void mpc_display_close(void);
