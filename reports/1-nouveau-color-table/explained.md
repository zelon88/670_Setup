# The color-table patch, in plain English

Read this before you send the patch. The kernel's rules for AI-assisted
patches (`Documentation/process/generated-content.rst`) say the person who
signs a patch must understand it and be able to defend every line of it.
Maintainers may ask you to explain it, and if you can't, they're entitled
to reject it without review.

## What's going on

Every monitor on the GTX 670 is driven by a **head**. Before a pixel goes out
of the card, the head looks its color up in a table, the **output LUT**
(look-up table). The table holds the gamma ramp, which is how brightness and
night-light apps work. A normal ramp is the **identity**: every value maps to
itself, so it changes nothing.

nouveau keeps **two copies** of each head's table in the card's memory. It
writes the new ramp into the spare copy and then points the head at it, so the
head never reads a half-written table. It switches to the other copy every
time it re-checks the table, and that happens on:

- every gamma change (any `xrandr --brightness`, brightness app or night light);
- every change to what the head shows on top of the picture, **the mouse
  pointer entering or leaving that monitor** included.

On two of the 670's three heads, **one of the two copies shows wrong colors**
(grayish blacks, a purple ring), even though both copies hold the same
identity ramp. So the wash came and went as the pointer moved, and each
`xrandr --brightness 1` moved it from one monitor to the other. Nobody knows
yet *why* that copy is bad.

## What the patch does

It adds one function and one check, both in
`drivers/gpu/drm/nouveau/dispnv50/head.c`:

1. **`nv50_head_lut_is_identity()`** walks the ramp. For entry `i` of `size`
   entries, the identity value is `i * 0xffff / (size - 1)`, rounded. If any
   red, green or blue value is more than **0x101** away from it, the ramp
   isn't identity. 0x101 (257) is one step of an 8-bit color, in the 16-bit
   units the ramp uses.
2. **In `nv50_head_atomic_check_lut()`**, after nouveau has checked that the
   ramp's size is one the head supports (256 or 1024 entries): if the head can
   run with no table at all (`!head->func->olut_identity`) and the ramp is
   identity, it sets `asyh->olut.handle = 0`, which switches the table off,
   and returns. Neither copy is read, so neither copy can show wrong colors.
   Any other ramp takes the old path unchanged.

It also adds `#include <linux/math.h>`, for `abs()` and `DIV_ROUND_CLOSEST()`.

## Questions reviewers may ask

**Why not fix the real cause?** Nobody knows it yet, which is why it's an
RFC (Request For Comments). The patch avoids the bad copy instead of
repairing it. The notes ask the maintainers for ideas, and you've offered to
run tests.

**Why a tolerance of 0x101 rather than exact?** X builds its 1024-entry ramp
from a 256-entry color map, so even X's "identity" is a staircase: each value
repeated 4 times, up to 213 (0.83 of an 8-bit step) off the straight line. An
exact check would never match X, and the fix would do nothing. amdgpu does
the same thing with a ±1 tolerance (`__is_lut_linear()`), which X's ramp
doesn't meet.

**Could switching the table off change anyone's colors?** Only for a ramp
that is within one 8-bit step of identity, which is what the user asked for
anyway, give or take the staircase. A real brightness or night-light ramp is
far outside that, so it still loads.

**Why only heads without `olut_identity`?** Newer heads (Turing and later,
`headc57d`/`headca7d`) can't run without a table: nouveau loads an identity
table into them itself. The patch leaves those alone.

**Why after the size check and not before?** So an unsupported table size is
still rejected with an error, as before, and so the loop never runs over more
than 1024 entries.

**What about night light?** A non-identity ramp still uses the table, so the
wash can come back while night light is on. The commit message says so.

**Did you test it?** Yes, this exact change in Ubuntu's 6.8 kernel on the GTX
670 (after you rerun `nouveau-lut.sh` and reboot: the README's checklist). On
the newest kernel (7.4-rc7) it was only compiled, because the NVIDIA driver
for your 1660 Ti doesn't build on newer kernels, so you can't boot one.

**No `Fixes:` tag?** That tag names the commit that caused a bug, and nobody
knows which one did.
