# Upstream bug reports

Four bugs this kit works around, written up for the people who can fix
them for everyone. Each folder holds text that is ready to paste, plus a note
at the top saying where it goes.

| # | Bug | Goes to | Files | Ready? |
|---|---|---|---|---|
| 1 | Two 670 monitors wash out (purple ring) | nouveau GitLab issue (posted: #531), then an RFC patch by email to the dri-devel and nouveau lists | `1-nouveau-color-table/` | After the test in step 1 below |
| 2 | A 670 monitor goes black when another one is re-set | X.org GitLab issue (posted: #1965) | `2-xserver-reverse-prime/issue.md` | Yes |
| 3 | The 1908FP on DVI-D isn't detected | Comment on nouveau issue #507 (same bug, GTX 660) | `3-nouveau-dvi-hotplug/comment-507.md` | Yes; a VBIOS dump makes it better |
| 4 | A second 3D program on the 670 kills X's channel | Comment on nouveau issue #518 (same failure, GTX 660) | `4-nouveau-two-contexts/comment-518.md` | Yes |

Report 1 is the one that fixes something everyone can see, and the only one
with a patch for the kernel. Reports 3 and 4 are comments, so they cost the
developers the least time.

## Once, before you post

1. **A gitlab.freedesktop.org account** (nouveau and X.org both use it). Put
   your real name in the profile, HonestRepair as the organisation, and the
   website. That is where the brand shows: maintainers judge the reporter by
   the quality of the report and look at the profile. Keep the reports
   themselves free of promotion. If GitLab refuses a new account something,
   the error page says how to get verified.
2. **One identity everywhere.** For the kernel patch it is
   `Your Name (HonestRepair) <email>`, the kernel's own documented way to show
   an organisation (`submitting-patches.rst`, "From Line"). Use an email
   address you will keep reading: review comments arrive there, and you have
   to answer them. Everything in the patch, your name and email included, is
   public and permanent. That is clause (d) of the Developer's Certificate of
   Origin, which your Signed-off-by line accepts.
3. **git send-email, for the patch only.** Gmail's web page breaks patches,
   so they go out with git:
   ```
   sudo apt install git-email
   git config --global sendemail.smtpServer smtp.gmail.com
   git config --global sendemail.smtpServerPort 587
   git config --global sendemail.smtpEncryption tls
   git config --global sendemail.smtpUser YOU@gmail.com
   ```
   Gmail wants an app password for this (Google Account, Security, 2-Step
   Verification, App passwords). git asks for it when it sends. Posts from
   non-members of a list may wait for a moderator. Subscribing to dri-devel
   (with delivery turned off) avoids that.

## The order

1. **Test the exact patch.** The patch notes say this exact change was tested
   on this PC, so run it first:
   ```
   sudo bash ~/Desktop/GTX670-setup/nouveau-lut.sh
   ```
   Reboot, then run `check.sh`: its color-table line must say "the code sent
   upstream". With the pointer parked on the U2211H (far left), run this
   6 times:
   ```
   xrandr --output HDMI-1-1 --brightness 1 --output DVI-D-1-1 --brightness 1
   ```
   Then move the pointer on and off both right-hand monitors. Neither should
   wash out. If one does, stop and don't send anything: the patch notes would
   be wrong.
2. **Read `1-nouveau-color-table/explained.md`.** You sign the patch, so you
   must be able to explain it.
3. **Post `1-nouveau-color-table/issue.md`** on the nouveau GitLab. Attach the
   clip of the ring without its sound (the sound isn't needed and may have
   picked up the room):
   ```
   ffmpeg -i ~/Downloads/20261218_001129.mp4 -an -vf scale=1280:-2 -crf 28 ~/ring.mp4
   ```
   Note the issue number GitLab gives it. **Done: #531**, which
   `send-patch.sh` now puts in the patch by itself.
4. **Send the patch:**
   ```
   cd ~/Desktop/GTX670-setup/reports/1-nouveau-color-table
   bash send-patch.sh           # prepares out/..., runs checkpatch
   bash send-patch.sh --test    # mails it to you only: check it arrived intact
   bash send-patch.sh --send    # mails the maintainers and both lists
   ```
   It asks for your name, email and organisation each time, and git asks you
   to confirm before every email. Within minutes the patch shows up at
   https://lore.kernel.org/dri-devel/. Add that link as a comment on your
   GitLab issue.
5. **Post `2-xserver-reverse-prime/issue.md`** on the X.org GitLab.
   **Done: #1965.**
6. **Post the two comments**, 3 and 4. For 3, the note at the top shows the
   one command that dumps the VBIOS to attach.

## After posting

- Answer every reply within a few days, in plain text, with your answers
  between the quoted lines you're replying to ("interleaved"), not on top.
  In Gmail, turn on "Plain text mode" in the compose window's menu.
  Thank the reviewers.
- If a reviewer asks for a change, bring the email back to Claude. A new
  version goes out as `[RFC PATCH v2]`, with what changed since v1 written
  below its `---` line, and gets tested here again first.
- Silence is normal. Reviews take 2 to 3 weeks. Wait at least a week before
  asking for news, and after a couple of weeks with no reply, send the same
  patch again with `RESEND` in the subject.

## How the kit follows the AI rules

The kernel has written rules for AI-assisted patches
(`Documentation/process/coding-assistants.rst` and `generated-content.rst`).
The patch follows them:

- Claude adds no Signed-off-by line and sends nothing. You add the line, and
  you send.
- The AI's part is disclosed in the commit message, and in more detail below
  the `---` line.
- It was built and checked: on 7.4-rc7 it compiles with no warnings at `W=1`,
  checkpatch `--strict` is clean, and it was tested on this PC's 6.8 kernel.
- What wasn't done is stated: no root cause, no Fixes: tag, no test on a newer
  kernel (the NVIDIA driver your 1660 Ti needs doesn't build there), no
  sparse, no other architectures.

The kernel rules also say to check whether a bug is a security hole, but to
leave that call to you. My read is that none of these are. Report 4 lets a
program run by the user at the desk crash that user's own display. It is
already public in #518 and #378, and GPU hangs like it are handled as ordinary
bugs. If you see it differently, don't post report 4 publicly: ask first.

Mesa, which also lives on freedesktop.org, accepts AI-assisted work as long
as its author understands it and takes responsibility. I found no written
policy for the X server. The issue and both comments disclose Claude's help
in one line each.

## What's verified and what isn't

- **1:** Tested on 6.8 on this PC (step 1 repeats that test on the exact
  code). Compiled on 7.4-rc7. Why one table copy shows wrong colors is
  unknown.
- **2:** Seen and worked around on xserver 21.1.12. On the `main` branch it
  comes from reading the code: half of it was fixed in February (febc30a7),
  and the patch applies to `main` but was never built or run.
- **3:** The HPD code path is read from the source, the same in 6.8 and
  7.4-rc7. The I2C bus pairing is a guess, which the VBIOS dump can confirm.
- **4:** Real log lines from the journal of 2026-12-16 and 17. No fix is
  proposed.
