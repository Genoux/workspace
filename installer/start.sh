#!/bin/bash
# Runs at login on the live system's first console: the installer under
# kmscon, which draws real fonts and colors, or on the plain console when
# kmscon cannot start (no usable display device).
# kmscon restarts its program whenever it ends, so its program (--session)
# turns a stopped installer into a shell instead of a loop.
here="$(dirname "$(readlink -f "$0")")"

if [[ ${1:-} == --session ]]; then
    # Only a clean exit (the failure screen's "open a shell") leaves for a root
    # prompt; a crash starts the installer over, its error kept in the journal.
    until "$here/ui.sh" 2> >(systemd-cat --identifier=installer-ui); do :; done
    exec zsh -l
fi

# kmscon 10's freetype engine reads --font-size as the cell height in pixels
# (17 gave an 8x17 cell on a 1920x1080 laptop), not as points, and JetBrains
# Mono's cell is about 0.47 of that wide. This is the size that fits ui.sh's
# 87x31 panel on the screen with a small margin.
font_size() {
    local width height
    IFS=, read -r width height </sys/class/graphics/fb0/virtual_size 2>/dev/null || {
        echo 16
        return
    }
    awk -v width="$width" -v height="$height" 'BEGIN {
        size = height / 34
        if (width / (0.47 * 91) < size) size = width / (0.47 * 91)
        size = int(size)
        print (size < 12 ? 12 : size)
    }'
}

# The boot splash is still up (the ISO's build.sh keeps it) and gives the
# display to kmscon only once gone. Not --retain-splash: that leaves the first
# console locked to the exited plymouthd, and kmscon then never switches away.
plymouth quit 2>/dev/null || true
while plymouth --ping 2>/dev/null; do sleep 0.05; done
# A static, keyboard-only screen: no mouse (Ctrl+wheel zoomed the font), and
# every kmscon shortcut emptied, which disables it (kmscon --help): zoom,
# scrollback and rotation would move the panel, and the session ones open a
# root shell beside the installer.
kmscon_static=(--no-mouse)
for grab in scroll-up scroll-down page-up page-down zoom-in zoom-out \
    session-next session-prev session-close terminal-new rotate-cw rotate-ccw; do
    kmscon_static+=("--grab-$grab=")
done
# Its log would print on this console until it switches away; the journal keeps it.
systemd-cat --identifier=kmscon kmscon --vt=2 --switchvt "${kmscon_static[@]}" \
    --font-name "JetBrainsMono Nerd Font Mono" --font-size "$(font_size)" \
    --palette-black 16,16,16 -l -- "$here/start.sh" --session &
kmscon_pid=$!
sleep 3
if kill -0 "$kmscon_pid" 2>/dev/null; then
    wait "$kmscon_pid"
else
    TERM=linux "$here/ui.sh"
fi
