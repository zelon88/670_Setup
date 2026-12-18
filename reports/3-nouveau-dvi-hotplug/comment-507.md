<!-- Post as a comment on https://gitlab.freedesktop.org/drm/nouveau/-/issues/507
     ("Nouveau GK104: DVI-D connector remains disconnected/empty EDID despite
     being readable on I2C bus"). Paste everything below this note.
     Optional, makes it much more useful: attach the VBIOS, so the developers
     can read the DCB's connector and I2C tables:
       sudo sh -c 'for d in /sys/kernel/debug/dri/*/; do grep -qs nouveau "$d/name" && cat "$d/vbios.rom" && break; done' > gtx670-vbios.rom
     then check it isn't empty (ls -l gtx670-vbios.rom; a GK104 VBIOS is
     tens of KiB). A VBIOS holds no personal data. If you don't attach one,
     delete the sentence about it in point 2. -->

Same here, on a different GK104 board: Gigabyte GeForce GTX 670 (`10de:1189`,
VBIOS `80.04.31.00.58`), Ubuntu kernel 6.8.0-155, with a Dell 1908FP on
DVI-D-1. As in this report, the monitor's EDID is on nvkm `bus-0008`:

- `/dev/i2c-N` for `nvkm-0000:0c:00.0-bus-0008` returns a valid EDID (checksum
  OK, 20 of 20 reads, including a combined write+read `I2C_RDWR` transfer like
  the kernel's), and the monitor answers DDC/CI there (`ddcutil`).
- DVI-D-1 stays disconnected. In two boots nouveau logged
  `DDC responded, but no EDID for DVI-D-1` (11 times each). In 15 other boots
  it logged nothing about DVI-D-1 at all.

Two things that may help:

1. **When HPD reads low, DDC is never probed.** `nvkm_outp_detect()`
   (`nvkm/engine/disp/outp.c`, unchanged up to v7.4-rc7) has this comment for a
   low HPD GPIO on DVI/HDMI: "we're returning UNKNOWN, and the DRM will probe
   DDC instead". But only DP returns early, and for other outputs it returns
   `ret`, which is the GPIO value, 0. `nvkm_uoutp_mthd_detect()` maps 0 to
   `NOT_PRESENT`, so `nouveau_connector_ddc_detect()` skips the encoder without
   probing DDC. On this board DVI-D-1's HPD usually reads low, which explains
   the boots with no message. (The monitor may be holding HPD low itself: its
   VGA input is connected to another PC and its input selection is on Auto.)
   It may also be the Kepler regression reported here, if older code probed
   DDC in this case.
2. **When HPD reads high, DVI-D-1's probe answers but the EDID read fails.**
   The EDID reads fine on bus-0008 from user space, so DVI-D-1 may be paired
   with a different I2C bus than the one the monitor is on. A VBIOS dump is
   attached so the DCB connector and I2C tables can be checked.

**Workaround that works:** forcing the connector on with the EDID saved from
bus-0008:

```
video=DVI-D-1:e drm.edid_firmware=DVI-D-1:edid/dell-1908fp.bin
```

(the EDID file goes in `/lib/firmware/edid/`). The monitor then runs at
1280x1024 75 Hz on DVI-D-1, so the output itself works. Only detection fails.
`echo on > /sys/class/drm/card1-DVI-D-1/status` plus a debugfs
`edid_override` does the same at runtime.

I worked through this with an AI coding assistant (Claude) that read the
nouveau source. I ran all the tests on this machine.
