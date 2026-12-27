/* SPDX-License-Identifier: GPL-2.0-or-later */
/* Only the display's master may draw, and a program that finds another master
 * cannot start. The kernel looks at who is master when a frame begins, not while
 * it is sent. So a helper thread gives that up again a few microseconds into
 * each frame, and other programs find a free display.
 *
 * A program can also hold the display for seconds before it shows anything. Our
 * frames then go through its own open file, on our own picture. */
#define _GNU_SOURCE
#include "selector_opening.h"
#include "selector_logic.h"
#include <dirent.h>
#include <drm/drm.h>
#include <drm/drm_fourcc.h>
#include <drm/drm_mode.h>
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <sched.h>
#include <semaphore.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

#define CARD "/dev/dri/card0"
#define W 320
#define H 240
#ifndef DRM_IOCTL_MODE_CLOSEFB
struct drm_mode_closefb { uint32_t fb_id, pad; };
#define DRM_IOCTL_MODE_CLOSEFB DRM_IOWR(0xD0, struct drm_mode_closefb)
#endif

static int card = -1;
static struct opening state;
static uint32_t connector, handle, *mapped;
static size_t mapped_bytes, stride;
static struct drm_mode_crtc scanout;
static unsigned dirty_top = H, dirty_bottom;
static pid_t holder; /* The program that has the display. */

static sem_t frame_ahead;
static atomic_bool waiting, claimed;
static atomic_int hold_ns = 4000;

static int request(int fd, unsigned long what, void *arg)
{
    int result;
    do result = ioctl(fd, what, arg); while (result < 0 && errno == EINTR);
    return result;
}

/* Duplicates of a process's open files of the display. */
static int borrow(pid_t pid, int *files, int room)
{
    char path[32], target[32];
    snprintf(path, sizeof path, "/proc/%d/fd", (int)pid);
    DIR *dir = opendir(path);
    int count = 0, from = dir ? (int)syscall(SYS_pidfd_open, pid, 0) : -1;
    struct dirent *entry;
    while (from >= 0 && count < room && (entry = readdir(dir))) {
        ssize_t length = readlinkat(dirfd(dir), entry->d_name, target, sizeof target - 1);
        if (length != sizeof CARD - 1 || memcmp(target, CARD, sizeof CARD - 1)) continue;
        files[count] = (int)syscall(SYS_pidfd_getfd, from, atoi(entry->d_name), 0);
        if (files[count] >= 0) ++count;
    }
    if (from >= 0) close(from);
    if (dir) closedir(dir);
    return count;
}

static int put_on_panel(int fd, uint32_t picture)
{
    scanout.fb_id = picture;
    return request(fd, DRM_IOCTL_MODE_SETCRTC, &scanout);
}

static int send_rows(int fd, uint32_t picture)
{
    struct drm_clip_rect rows = {0, (unsigned short)dirty_top, W, (unsigned short)dirty_bottom};
    struct drm_mode_fb_dirty_cmd dirty = {.fb_id = picture, .num_clips = 1, .clips_ptr = (uintptr_t)&rows};
    return request(fd, DRM_IOCTL_MODE_DIRTYFB, &dirty);
}

static int64_t nanoseconds(void)
{
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    return (int64_t)now.tv_sec * 1000000000 + now.tv_nsec;
}

static void *release_each_frame(void *unused)
{
    for (;;) {
        while (sem_wait(&frame_ahead) < 0) {}
        atomic_store(&waiting, true);
        while (!atomic_load(&claimed)) sched_yield();
        for (int64_t until = nanoseconds() + atomic_load(&hold_ns); nanoseconds() < until;) {}
        request(card, DRM_IOCTL_DROP_MASTER, NULL);
        atomic_store(&claimed, false);
    }
    return unused;
}

/* 1 while another program is the master. */
static int as_own_master(int (*work)(int, uint32_t), uint32_t picture)
{
    for (int attempt = 0; attempt < 8; ++attempt) {
        atomic_store(&waiting, false);
        sem_post(&frame_ahead);
        while (!atomic_load(&waiting)) sched_yield();
        bool busy = request(card, DRM_IOCTL_SET_MASTER, NULL) < 0;
        atomic_store(&claimed, true);
        int result = busy ? 1 : work(card, picture), error = errno;
        while (atomic_load(&claimed)) sched_yield();
        if (busy || result == 0 || error != EACCES) return result;
        if (atomic_load(&hold_ns) < 200000) atomic_store(&hold_ns, atomic_load(&hold_ns) * 2); /* Too soon. */
    }
    return -1;
}

static int as_program(pid_t pid, int (*work)(int, uint32_t), uint32_t picture)
{
    int files[4], count = borrow(pid, files, 4), result = -1;
    for (int i = 0; i < count; ++i) {
        if (result < 0) result = work(files[i], picture);
        close(files[i]);
    }
    return result;
}

static int as_master(int (*work)(int, uint32_t), uint32_t picture)
{
    int result = as_own_master(work, picture);
    if (result <= 0 || (holder && (result = as_program(holder, work, picture)) == 0)) return result;
    DIR *dir = opendir("/proc");
    struct dirent *entry;
    result = -1;
    while (dir && result < 0 && (entry = readdir(dir))) {
        holder = atoi(entry->d_name);
        if (holder > 0 && holder != getpid()) result = as_program(holder, work, picture);
    }
    if (dir) closedir(dir);
    return result;
}

static uint32_t on_panel(void)
{
    struct drm_mode_crtc now = {.crtc_id = scanout.crtc_id};
    return request(card, DRM_IOCTL_MODE_GETCRTC, &now) == 0 ? now.fb_id : 0;
}

/* Every pixel black, in a picture of the kind ours can stand in for. */
static bool is_empty(uint32_t picture)
{
    struct drm_mode_fb_cmd info = {.fb_id = picture};
    if (!picture || request(card, DRM_IOCTL_MODE_GETFB, &info) < 0 || !info.handle) return false;
    bool empty = false;
    struct drm_mode_map_dumb map = {.handle = info.handle};
    size_t bytes = (size_t)info.pitch * info.height;
    if (info.bpp == 32 && info.width == W && info.height == H && request(card, DRM_IOCTL_MODE_MAP_DUMB, &map) == 0) {
        uint64_t *data = mmap(NULL, bytes, PROT_READ, MAP_SHARED, card, map.offset);
        if (data != MAP_FAILED) {
            size_t i = 0;
            while (i < bytes / 8 && !(data[i] & 0x00ffffff00ffffffu)) ++i;
            empty = i == bytes / 8;
            munmap(data, bytes);
        }
    }
    struct drm_gem_close done = {.handle = info.handle};
    request(card, DRM_IOCTL_GEM_CLOSE, &done);
    return empty;
}

/* The panel's one connector, its 320x240 mode and what drives it. */
static int find_panel(void)
{
    uint32_t crtcs[4], connectors[4], encoders[4];
    struct drm_mode_modeinfo modes[8];
    struct drm_mode_card_res all = {.crtc_id_ptr = (uintptr_t)crtcs, .connector_id_ptr = (uintptr_t)connectors,
                                    .count_crtcs = 4, .count_connectors = 4};
    if (request(card, DRM_IOCTL_MODE_GETRESOURCES, &all) < 0 || !all.count_crtcs || all.count_connectors != 1) return -1;
    struct drm_mode_get_connector panel = {.connector_id = connector = connectors[0], .modes_ptr = (uintptr_t)modes,
        .count_modes = 8, .encoders_ptr = (uintptr_t)encoders, .count_encoders = 4};
    if (request(card, DRM_IOCTL_MODE_GETCONNECTOR, &panel) < 0 || panel.count_modes > 8) return -1;
    for (unsigned i = 0; i < panel.count_modes; ++i)
        if (modes[i].hdisplay == W && modes[i].vdisplay == H) {
            scanout = (struct drm_mode_crtc){.crtc_id = crtcs[0], .set_connectors_ptr = (uintptr_t)&connector,
                                             .count_connectors = 1, .mode = modes[i], .mode_valid = 1};
            return 0;
        }
    return -1;
}

int opening_screen_open(void)
{
    card = open(CARD, O_RDWR | O_CLOEXEC);
    if (card < 0) { perror("opening screen"); return -1; }
    request(card, DRM_IOCTL_DROP_MASTER, NULL); /* The first to open the display is its master. */
    struct drm_mode_create_dumb buffer = {.width = W, .height = H, .bpp = 32};
    if (find_panel() < 0 || request(card, DRM_IOCTL_MODE_CREATE_DUMB, &buffer) < 0) goto fail;
    handle = buffer.handle;
    struct drm_mode_fb_cmd2 picture = {.width = W, .height = H, .pixel_format = DRM_FORMAT_XRGB8888,
                                       .handles = {handle}, .pitches = {buffer.pitch}};
    struct drm_mode_map_dumb map = {.handle = handle};
    if (request(card, DRM_IOCTL_MODE_ADDFB2, &picture) < 0 || request(card, DRM_IOCTL_MODE_MAP_DUMB, &map) < 0) goto fail;
    void *address = mmap(NULL, buffer.size, PROT_READ | PROT_WRITE, MAP_SHARED, card, map.offset);
    if (address == MAP_FAILED) goto fail;
    mapped = address;
    mapped_bytes = buffer.size;
    stride = buffer.pitch / sizeof *mapped;
    state = (struct opening){.ours = picture.fb_id, .menu = on_panel()};
    pthread_t releaser;
    if (sem_init(&frame_ahead, 0, 0) < 0 || pthread_create(&releaser, NULL, release_each_frame, NULL) != 0) goto fail;
    return 0;
fail:
    perror("opening screen");
    opening_screen_close();
    return -1;
}

void opening_screen_draw(const uint32_t *pixels, unsigned top, unsigned bottom)
{
    for (unsigned y = top; y < bottom; ++y) memcpy(mapped + y * stride, pixels + y * W, W * sizeof *pixels);
    if (top < dirty_top) dirty_top = top;
    if (bottom > dirty_bottom) dirty_bottom = bottom;
}

int opening_screen_show(int64_t now)
{
    uint32_t shown = on_panel(), under = state.covered;
    int result = 0;
    switch (opening_next(&state, shown, is_empty(opening_theirs(&state, shown)), now)) {
    case OPENING_START:
    case OPENING_COVER:
        result = as_master(put_on_panel, state.ours);
        break;
    case OPENING_DRAW:
        if (dirty_top < dirty_bottom) result = as_master(send_rows, state.ours);
        break;
    case OPENING_UNCOVER:
        if (as_master(put_on_panel, under) == 0) state.covered = 0;
        break;
    case OPENING_WAIT:
        break;
    case OPENING_DONE:
        return 1;
    }
    if (result == 0) {
        dirty_top = H;
        dirty_bottom = 0;
    }
    return 0;
}

void opening_screen_close(void)
{
    if (state.covered && on_panel() == state.ours) as_master(put_on_panel, state.covered);
    if (mapped) munmap(mapped, mapped_bytes);
    if (card >= 0) close(card); /* Takes our picture off the panel if it is still there. */
    card = -1;
    mapped = NULL;
}

int opening_screen_keep(void)
{
    int file, result = -1;
    if (borrow(getpid(), &file, 1) != 1) return -1;
    uint32_t crtcs[4];
    struct drm_mode_card_res all = {.crtc_id_ptr = (uintptr_t)crtcs, .count_crtcs = 4};
    if (request(file, DRM_IOCTL_MODE_GETRESOURCES, &all) == 0 && all.count_crtcs) {
        struct drm_mode_crtc now = {.crtc_id = crtcs[0]};
        if (request(file, DRM_IOCTL_MODE_GETCRTC, &now) == 0 && now.fb_id) {
            struct drm_mode_closefb keep = {.fb_id = now.fb_id};
            result = request(file, DRM_IOCTL_MODE_CLOSEFB, &keep);
        }
    }
    close(file);
    return result;
}
