#!/bin/bash
# Prepares the nouveau RFC patch for you to send, and sends it when you ask.
#
#   bash send-patch.sh            prepare only: out/<patch>, checkpatch, the command
#   bash send-patch.sh --test     prepare, then mail it to yourself only
#   bash send-patch.sh --send     prepare, then mail it to the maintainers and lists
#
# The patch gets "Closes: https://gitlab.freedesktop.org/drm/nouveau/-/issues/531",
# the GitLab issue for this bug (issue.md, posted 2026-12-18). --issue N
# names another issue instead, and --issue "" leaves the line out.
#
# It asks for your name, email and (optionally) organisation, puts them in the
# From: line and adds your Signed-off-by: line. Only you can add that line:
# it certifies the Developer's Certificate of Origin (see README.md), and the
# kernel's rules forbid an AI from adding it. Sending needs git send-email
# (sudo apt install git-email) set up for your mail account (README.md).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$(ls "$HERE"/0001-*.patch)"
OUT="$HERE/out"
CP="$OUT/checkpatch"
GIT_PLAIN="https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/scripts"

# From scripts/get_maintainer.pl on v7.4-rc7 (2026-12-18).
TO=("Lyude Paul <lyude.paul@maintainer.cc>" "Danilo Krummrich <dakr@kernel.org>")
CC=("dri-devel@lists.freedesktop.org" "nouveau@lists.freedesktop.org"
    "David Airlie <airlied@gmail.com>" "Simona Vetter <simona@ffwll.ch>"
    "Maarten Lankhorst <maarten.lankhorst@linux.intel.com>"
    "Maxime Ripard <mripard@kernel.org>" "Thomas Zimmermann <tzimmermann@suse.de>")

issue=531 mode=prepare
while (($#)); do
    case "$1" in
        --issue) (($# >= 2)) || { echo "--issue needs a number"; exit 2; }; issue="$2"; shift 2 ;;
        --test) mode=test; shift ;;
        --send) mode=send; shift ;;
        *) sed -n '2,16p' "$0"; exit 2 ;;
    esac
done
[[ -z "$issue" || "$issue" =~ ^[0-9]+$ ]] || { echo "--issue takes the issue number, e.g. --issue 531"; exit 2; }

ask() { # ask VAR "prompt" "default"
    local reply
    read -r -p "$2${3:+ [$3]}: " reply
    printf -v "$1" '%s' "${reply:-$3}"
}
echo "Your identity for the From: and Signed-off-by: lines (a known identity: the"
echo "kernel takes no anonymous patches; most people use their full name)."
ask NAME "Full name" "$(git config user.name || true)"
ask EMAIL "Email (the one you send from)" "$(git config user.email || true)"
ask ORG "Organisation, shown as 'Name (Org)', or empty" ""
[[ -n "$NAME" && "$EMAIL" == *@* ]] || { echo "A name and an email are needed."; exit 1; }
[[ "$NAME" == *" "* ]] ||
    echo "Note: \"$NAME\" looks like a handle. A full name is the usual known identity."
WHO="$NAME${ORG:+ ($ORG)} <$EMAIL>"

mkdir -p "$OUT"
patch="$OUT/$(basename "$SRC")"
python3 - "$SRC" "$patch" "$WHO" "$issue" <<'EOF'
import sys
src, dst, who, issue = sys.argv[1:]
lines = open(src).read().split('\n')
i = lines.index('From: YOUR NAME <you@example.com>')
lines[i] = 'From: ' + who
sep = lines.index('---')
tags = []
if issue:
    tags.append('Closes: https://gitlab.freedesktop.org/drm/nouveau/-/issues/' + issue)
tags.append('Signed-off-by: ' + who)
if lines[sep - 1].strip():
    tags.insert(0, '')  # trailers are their own paragraph
lines[sep:sep] = tags
open(dst, 'w').write('\n'.join(lines))
EOF
echo
echo "Prepared: $patch"

# checkpatch.pl, with the two data files it reads from its own folder.
mkdir -p "$CP"
for f in checkpatch.pl spelling.txt const_structs.checkpatch; do
    [[ -s "$CP/$f" ]] || curl -fsS --max-time 60 -o "$CP/$f" "$GIT_PLAIN/$f" ||
        { echo "Couldn't download $f, so checkpatch was skipped."; f=""; break; }
done
if [[ -n "${f:-}" ]]; then
    echo "== checkpatch.pl --strict"
    perl "$CP/checkpatch.pl" --no-tree --strict "$patch" | grep -E '^(ERROR|WARNING|CHECK|total)' || true
fi

# The patch notes say this exact change was tested on this machine.
if ! journalctl -k -b --no-pager -o cat 2>/dev/null | grep 'leaves the output LUT off (RFC version)' >/dev/null; then
    echo
    echo "WARNING: this boot isn't running the RFC build of nouveau-lut, but the patch"
    echo "notes say this exact change was tested here. First run"
    echo "  sudo bash $HOME/Desktop/GTX670-setup/nouveau-lut.sh"
    echo "reboot, and repeat the tests in README.md."
fi

to_args=() cc_args=()
for t in "${TO[@]}"; do to_args+=(--to="$t"); done
for c in "${CC[@]}"; do cc_args+=(--cc="$c"); done
echo
echo "To send it yourself:"
printf '  git send-email --from=%q --suppress-cc=self --confirm=always' "$WHO"
printf ' %q' "${to_args[@]}" "${cc_args[@]}" "$patch"
echo

case "$mode" in
    prepare) exit 0 ;;
esac
git send-email --help >/dev/null 2>&1 ||
    { echo; echo "git send-email isn't installed: sudo apt install git-email (README.md)"; exit 1; }

echo
read -r -p "Have you read explained.md, and can you answer questions about every line of this patch? [y/N] " ok
[[ "$ok" == [yY]* ]] || { echo "Not sent."; exit 1; }

if [[ "$mode" == test ]]; then
    git send-email --from="$WHO" --to="$EMAIL" --suppress-cc=all --confirm=always "$patch"
    echo "Check that it arrived intact: tabs kept, no wrapped lines."
else
    git send-email --from="$WHO" --suppress-cc=self --confirm=always \
        "${to_args[@]}" "${cc_args[@]}" "$patch"
    echo "Sent. It shows up at https://lore.kernel.org/dri-devel/ within minutes; add that"
    echo "link to the GitLab issue."
fi
