<!-- POSTED 2026-12-18 as xserver #1965:
     https://gitlab.freedesktop.org/xorg/xserver/-/issues/1965
     Post at: https://gitlab.freedesktop.org/xorg/xserver/-/issues/new
     (needs a gitlab.freedesktop.org account; X.org takes no issues on GitHub).
     Title: the "# " line below, without the "# ".
     Description: everything from "## Setup" to the end.
     Checked against the main branch on 2026-12-18 (master is retired since
     February 2026). The patch applies to main but is untested: X wasn't
     rebuilt on this machine. -->

# modesetting: reverse-PRIME sink detach removes the framebuffer other sink CRTCs scan out

## Setup

- Seen on xserver 21.1.12 (Ubuntu 24.04, `2:21.1.12-1ubuntu1.9`), kernel 6.8.
- Source: NVIDIA proprietary 570 (GTX 1660 Ti). Sink output: modesetting with
  glamor on nouveau (GTX 670, GK104), so `reverse_prime_offload_mode` is TRUE.
- Three outputs on the sink.

## What happens (21.1.12)

After an output on the sink is re-set, another output on the sink keeps its
mode and signal but goes black. `DRM_IOCTL_MODE_GETCRTC` on that CRTC shows a
valid mode with `fb_id 0`, and its primary plane has no framebuffer. On
nouveau, the hardware cursor then draws over uncleared VRAM ("static"). Windows
on that output never appear.

It reproduces every time: with two or more sink outputs on, change the mode of
any sink output except the one that was set last. The output that was set last
loses its picture.

## Cause (21.1.12)

1. In reverse-PRIME offload mode, `drmmode_crtc_get_fb_id()` left `*fb_id` at
   0, so every `drmmode_set_mode_major()` on a sink CRTC imported a new
   framebuffer for the shared `front_bo` and overwrote `drmmode->fb_id`.
2. When a CRTC's scanout pixmap is detached (every RandR set of that CRTC goes
   through `RRCrtcDetachScanoutPixmap`), `drmmode_set_target_scanout_pixmap_gpu()`
   calls `drmModeRmFB(drmmode->fb_id)`. That id is usually being scanned out by
   a different, still-active CRTC, and the kernel's `drm_framebuffer_remove()`
   disables that CRTC's primary plane (atomic drivers keep the CRTC on).

## On main

febc30a7 ("modesetting: properly use fb_id of front_bo for reverse PRIME CRTC",
!2064) fixed point 1: every sink CRTC now shares `drmmode->fb_id`. Point 2 is
still there, though. From reading the code, every sink CRTC now scans out the
framebuffer the detach path removes. So re-setting one sink output should now
blank **all** the other sink outputs, not only the last one set. I couldn't
test main on this machine.

!2395 fixes the same pattern in `ms_present_unflip()` (a framebuffer shared by
all CRTCs is removed while other CRTCs still show it), and !999 describes it
for rotation.

## Untested fix (against main)

Don't remove the shared framebuffer on detach.
`drmmode_xf86crtc_resize()` already replaces it (removing the old one after
the new one is in place), and `drmmode_free_bos()` already removes it. This
path only runs in reverse-PRIME offload mode, where every sink CRTC uses that
framebuffer.

```diff
--- a/hw/xfree86/drivers/modesetting/drmmode_display.c
+++ b/hw/xfree86/drivers/modesetting/drmmode_display.c
@@ -1986,10 +1986,8 @@ drmmode_set_target_scanout_pixmap_gpu(xf
 
     if (*target) {
         PixmapStopDirtyTracking(&(*target)->drawable, screenpix);
-        if (drmmode->fb_id) {
-            drmModeRmFB(drmmode->fd, drmmode->fb_id);
-            drmmode->fb_id = 0;
-        }
+        /* Keep drmmode->fb_id: every reverse-PRIME sink CRTC scans it out.
+         * drmmode_xf86crtc_resize() and drmmode_free_bos() remove it. */
         drmmode_crtc->prime_pixmap_x = 0;
         *target = NULL;
     }
```

On 21.1.12, switching the blacked-out output to a narrower mode and back
brings its picture back. That resizes the screen, so X imports a fresh
framebuffer and sets every sink CRTC to it, which fits the cause above.

The analysis and patch were done with help from an AI coding assistant
(Claude). I observed the problem and ran the tests on 21.1.12 on this machine.
