<!-- POSTED 2026-12-18 as nouveau #531:
     https://gitlab.freedesktop.org/drm/nouveau/-/issues/531
     Post at: https://gitlab.freedesktop.org/drm/nouveau/-/issues/new
     Title: the "# " line below, without the "# ".
     Description: everything from "## Hardware" to the end.
     Attach: a short clip or photo of the purple ring, e.g. trimmed from
     ~/Downloads/20261218_001129.mp4 (drag it into the description box).
     After posting, note the issue number for send-patch.sh --issue N, and
     once the patch is on the list, add its lore.kernel.org link as a comment. -->

# [GK104] Washed-out colours and a purple ring on two of three heads, toggled by cursor moves and gamma updates

## Hardware and software

- Gigabyte GeForce GTX 670 (GK104, `10de:1189`), VBIOS `80.04.31.00.58`
- Three monitors on the GTX 670:
  - Dell U2211H on DVI-I: never affected
  - Dell P2213 on HDMI (HDMI-to-DVI cable): affected
  - Dell 1908FP on DVI-D: affected. It is forced on with `video=DVI-D-1:e
    drm.edid_firmware=...` because nouveau doesn't detect it (see #507), but
    the P2213 isn't forced and shows the same thing.
- Kernel: Ubuntu `6.8.0-155-generic`. The LUT code involved is unchanged up to v7.4-rc7.
- X.Org 21.1.12, modesetting with glamor on the GTX 670 as a reverse-PRIME
  output sink for a GTX 1660 Ti on NVIDIA's proprietary driver. Mesa 24.2.8.

## What happens

Two of the three monitors keep switching between normal colours and washed-out
ones: blacks turn blue-grey and dark gradients get a purple ring. The
whole screen changes at once, and the third monitor never does it.
Screenshots of the affected screens are correct, and so are X's gamma ramps
and the `GAMMA_LUT` blobs (identity). Only the picture the head scans out is
wrong. The attached clip shows it.

## How to reproduce

With the pointer parked away from both affected monitors, run this a few times:

```
xrandr --output HDMI-1-1 --brightness 1 --output DVI-D-1-1 --brightness 1
```

It loads the same identity ramp every time, yet each run flips which of the
two monitors shows the wrong colours. Moving the pointer onto or off an
affected monitor does the same.

## What we found

`nv50_head_atomic_check_lut()` runs whenever colour management changes or the
head's window state changes (the cursor entering or leaving the head included).
Each run loads the ramp into the other of the head's two output LUT buffers
(`asyh->olut.buffer = !asyh->olut.buffer`). So the flips match the buffer
switches, and one of the two buffers on each affected head shows wrong colours
although both hold the same identity ramp.

Ruled out:
- the monitors: the wrong colours move between monitors as the buffers flip;
- X, the compositor, colour profiles and dithering;
- a split VRAM allocation: a debug patch that reallocated any split LUT buffer
  as contiguous found none, and the problem stayed.

Why one buffer shows wrong colours is still unknown.

## Workaround

Leaving the output LUT off when the ramp is identity, so neither buffer is
read, fixes it on this machine. The patch is going to dri-devel and nouveau as
an RFC: "[RFC PATCH] drm/nouveau/kms/nv50-: leave the output LUT off for an
identity ramp". Ideas on the root cause are welcome, and I can run tests on
this hardware.

The analysis and the patch were done with help from an AI coding assistant
(Claude). I made the observations and ran every test on this machine.
