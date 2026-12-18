<!-- Post as a comment on https://gitlab.freedesktop.org/drm/nouveau/-/issues/518
     ("nouveau fifo SCHED_ERROR 0a [CTXSW_TIMEOUT] kills compositor"). It is
     the same failure, and our triggers make it happen every time. Paste
     everything below this note. Don't re-run the triggers to get fresh logs:
     each one crashes or freezes X on this machine. These lines are from
     the journal of 2026-12-16 and 2026-12-17. -->

Possibly the same failure, on GK104 (GTX 670, `10de:1189`, VBIOS
`80.04.31.00.58`), and here it happens every time: **as soon as a second GR
context runs next to X's, a context switch times out and X's channel is
killed.**

Setup: Ubuntu kernel 6.8.0-155, Mesa 24.2.8, X.Org 21.1.12 with modesetting and
glamor on the GTX 670 as a reverse-PRIME output sink (the desktop renders on a
GTX 1660 Ti with NVIDIA's driver). So Xorg always has a GR channel on the 670
for the PRIME copies, and the 670 is otherwise idle.

Things that started a second GR context, and what followed (6 incidents,
first with nouveau's own context-switch firmware, then with NVIDIA's):

| Trigger | ctxsw firmware | Result |
|---|---|---|
| `Xvfb` with GLX (Mesa's EGL surfaceless probe opened the 670's render node), twice | nouveau | `CTXSW_TIMEOUT` about 4.5 s later, Xorg's channel killed, X crashed |
| `glxinfo` falling back to zink, whose NVK probe created and destroyed a channel | nouveau | no `SCHED_ERROR`, but Xorg's channel stalled (`nv50cal_space: -16` over and over), X froze |
| A small Vulkan clear+blit loop on NVK | nouveau | `CTXSW_TIMEOUT` in under 1 s, Xorg's channel killed |
| The same Vulkan loop | NVIDIA | X survived, but its channel broke (below) and the 670's monitors stopped updating |
| Steam's web helper probing VA-API (`nouveau_drv_video.so`) | NVIDIA | `gr: FECS 00000001`, then `CTXSW_TIMEOUT` 4 s later, Xorg's channel killed |

The Vulkan loop with nouveau's firmware, in full (with NVK's own traps on its
channel after the kill):

```
nouveau 0000:0c:00.0: fifo: SCHED_ERROR 0a [CTXSW_TIMEOUT]
nouveau 0000:0c:00.0: fifo:000000:0002:[Xorg[2279]] rc scheduled
nouveau 0000:0c:00.0: fifo:000000: rc scheduled
nouveau 0000:0c:00.0: fifo:000000:0002:0002:[Xorg[2279]] errored - disabling channel
nouveau 0000:0c:00.0: Xorg[2279]: channel 2 killed!
nouveau 0000:0c:00.0: gr: TRAP ch 4 [007f7bb000 gpu-load[17888]]
nouveau 0000:0c:00.0: gr: GPC1/TPC0/MP trap: global 00000004 [MULTIPLE_WARP_ERRORS] warp 3c000d [OOR_REG]
(320 such TRAP lines)
```

The same loop with NVIDIA's firmware (`NvGrUseFW=1`, with `nve4_fuc409c/d` and
`nve4_fuc41ac/d` extracted from 325.15): `gr: FECS 00000001` plus ctxctl status
dumps, then `gr: ILLEGAL_CLASS ch 2 [Xorg] subc 0 class 0000 mthd 2380..2390`
(X's channel lost its subchannel bindings), then the loop's channel trapped and
was killed, then `Xorg: nv50cal_space: -16` (34,000 lines). With external
firmware, `gf100_gr_ctxctl_isr()` only logs and acknowledges that FECS
interrupt, which may be related.

Full clocks don't help either: pstate `0f` (979 MHz core, 6007 MHz memory,
PCIe 8 GT/s) changed nothing.

Workaround here: keep the 670 display-only. NVK's ICD is hidden and
`nouveau_drv_video.so` is diverted, so nothing else opens a GR context on it. X
has been stable since. I can run tests on request. The Vulkan loop is a small
program I can share, but anything that makes a second context reproduces it.

I worked through this with an AI coding assistant (Claude). I ran all the tests
on this machine.
