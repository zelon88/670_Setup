#!/bin/sh
# Installed by nouveau-lut.sh as /etc/kernel/postinst.d/zz-nouveau-lut and
# /etc/kernel/header_postinst.d/zz-nouveau-lut: builds the patched nouveau
# (DKMS nouveau-lut/1) for each newly installed 6.8 kernel once its headers
# are there. It never fails the kernel install: if the build fails, the
# stock nouveau stays, the reason goes to /var/log/nouveau-lut.log, and the
# kit's check.sh says so.
kver="$1"
case "$kver" in
    6.8.0-*-generic) ;;
    *) exit 0 ;;
esac
[ -e "/lib/modules/$kver/build/include" ] || exit 0
[ -d /usr/src/nouveau-lut-1 ] || exit 0
dkms status nouveau-lut/1 -k "$kver" 2>/dev/null | grep -q ': installed' && exit 0
{
    echo "$(date '+%F %T')  building nouveau-lut for $kver"
    if dkms install nouveau-lut/1 -k "$kver"; then
        echo "$(date '+%F %T')  installed for $kver: reboot into it to use it"
    else
        echo "$(date '+%F %T')  FAILED for $kver: that kernel runs the stock nouveau"
    fi
} >> /var/log/nouveau-lut.log 2>&1
exit 0
