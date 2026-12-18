#!/bin/bash
# Fixes the washed-out monitors on the GTX 670: installs nouveau that leaves the
# card's color table (LUT) off while a monitor's gamma is the normal one,
# built by DKMS from Ubuntu's own nouveau source plus nouveau-lut/lut-off.patch.
#
#   sudo bash ~/Desktop/GTX670-setup/nouveau-lut.sh          install, then reboot
#   sudo bash ~/Desktop/GTX670-setup/nouveau-lut.sh --undo   remove, then reboot
#
# Why: the 670 shows each monitor through a color table that nouveau keeps in
# two buffers in the card's memory. It reloads the table into the other buffer
# on every gamma change and every change of what the monitor shows on top, the
# mouse pointer included. On the 22" P2213 (HDMI-1-1) and the 19" 1908FP
# (DVI-D-1-1) one of the two buffers shows wrong colors: washed out, with a
# purple ring in the wallpaper's glow. On 2026-12-18 resending the very same
# table with xrandr moved the ring from one of those monitors to the other on
# every run. Screenshots and X's and the kernel's tables are all correct, and
# the buffers are in one piece of memory (an earlier patch checked), so why
# one buffer goes wrong is unknown. X's normal table changes nothing, so the
# patch switches the card's table off for it: neither buffer is read. A
# brightness or night-light app that sets a different table still uses the
# buffers, so the wash can come back while one is active.
#
# What it installs:
#   /usr/src/nouveau-lut-1           DKMS package nouveau-lut/1 (nouveau-lut/)
#   .../updates/dkms/nouveau.ko.zst  for the running kernel; it takes the place
#                                    of the stock nouveau at the next boot
#   /etc/kernel/postinst.d/zz-nouveau-lut and header_postinst.d/zz-nouveau-lut
#                                    build it for each new 6.8 kernel. They
#                                    fetch that kernel's source from Ubuntu
#                                    (~260 MB) and never fail an upgrade: on
#                                    failure that kernel keeps the stock
#                                    nouveau (/var/log/nouveau-lut.log).
# Other installed kernels (6.8.0-55, 5.15) keep the stock nouveau.
#
# After the reboot, check.sh says whether the patched nouveau runs.
# If the 670's monitors stay dark after the reboot (the 1660 Ti's keep
# working), run --undo and reboot. If the desktop doesn't come up at all,
# pick "Advanced options" > 6.8.0-55-generic in the boot menu (it has the
# stock nouveau), run --undo there, and reboot.
set -euo pipefail
if [[ "${1:-}" == -h || "${1:-}" == --help ]]; then
    sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p}' "$0"
    exit 0
fi
[[ $EUID -eq 0 ]] || { echo "It needs root: sudo bash $0" >&2; exit 1; }

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG="$HERE/nouveau-lut.log"
PKG="nouveau-lut/1"
SRC="/usr/src/nouveau-lut-1"
HOOKS=(/etc/kernel/postinst.d/zz-nouveau-lut /etc/kernel/header_postinst.d/zz-nouveau-lut)
KVER="$(uname -r)"

log() { printf '%s  %s\n' "$(date '+%F %T')" "$*" | tee -a "$LOG"; }
added() { [[ -n "$(dkms status "$PKG" 2>/dev/null)" ]]; }

echo >> "$LOG"
case "${1:-}" in
    "") ;;
    --undo)
        rm -f "${HOOKS[@]}"
        if added; then
            dkms remove "$PKG" --all 2>&1 | tee -a "$LOG"
        fi
        rm -rf "$SRC"
        log "undo: the patched nouveau is gone ($(modinfo -n -k "$KVER" nouveau)). Reboot to apply."
        exit 0
        ;;
    *) echo "nouveau-lut.sh: unknown option $1 (--undo, or nothing)" >&2; exit 2 ;;
esac

[[ "$KVER" =~ ^6\.8\.0-[0-9]+-generic$ ]] ||
    { log "stopped: kernel $KVER isn't an Ubuntu 6.8 generic kernel; the patch is made for those"; exit 1; }
[[ -e "/lib/modules/$KVER/build/include" ]] ||
    { log "stopped: no headers for $KVER (sudo apt install linux-headers-$KVER)"; exit 1; }
for tool in dkms git patch dpkg-query; do
    command -v "$tool" >/dev/null || { log "stopped: $tool is missing"; exit 1; }
done
# The kit keeps nouveau out of the initramfs, so the module comes from the disk.
if lsinitramfs "/boot/initrd.img-$KVER" 2>/dev/null | grep -q '/nouveau\.ko'; then
    log "stopped: nouveau is in the initramfs, so the stock one would load first (see install.sh)"
    exit 1
fi

log "installing $PKG for $KVER"
rm -f "${HOOKS[@]}"
if added; then
    dkms remove "$PKG" --all 2>&1 | tee -a "$LOG"
fi
rm -rf "$SRC"
install -d "$SRC"
install -m 644 "$HERE/nouveau-lut/dkms.conf" "$HERE/nouveau-lut/lut-off.patch" "$SRC/"
install -m 755 "$HERE/nouveau-lut/prebuild.sh" "$SRC/"
if compgen -G "$HERE/nouveau-lut/src/*.tar.gz" >/dev/null; then
    install -d "$SRC/src"
    install -m 644 "$HERE"/nouveau-lut/src/*.tar.gz "$SRC/src/"
fi

dkms add "$PKG" 2>&1 | tee -a "$LOG"
log "building (about 2 minutes)"
if ! dkms install "$PKG" -k "$KVER" 2>&1 | tee -a "$LOG"; then
    log "stopped: the build failed; nothing changed for the next boot (details above and in /var/lib/dkms/nouveau-lut/1/build/make.log)"
    exit 1
fi

# The module the next boot loads must be ours, with the patch in it.
mod="$(modinfo -n -k "$KVER" nouveau)"
case "$mod" in
    */updates/dkms/*) ;;
    *) log "stopped: the next boot would still load $mod"; exit 1 ;;
esac
case "$mod" in
    *.zst) text="$(zstd -dc "$mod" | strings)" ;;
    *.xz)  text="$(xz -dc "$mod" | strings)" ;;
    *)     text="$(strings "$mod")" ;;
esac
grep -q 'nouveau-lut: a gamma ramp within one 8-bit step' <<<"$text" ||
    { log "stopped: $mod doesn't carry the patch"; exit 1; }

for hook in "${HOOKS[@]}"; do
    install -D -m 755 "$HERE/nouveau-lut/kernel-hook.sh" "$hook"
done
log "done: $mod is the patched nouveau. Reboot to use it, then run check.sh."
