#!/bin/bash
# The installer's screens: one centered panel that asks the questions, then
# hands an answers file to install.sh and shows its progress. Drawn by hand,
# not with gum: gum's widgets redraw whole lines and would erase the panel's
# borders.
# Usage: ui.sh [--preview]
#   --preview  walks every screen with sample disks and networks and fakes the
#              install, so the look can be tried in any terminal; it never
#              touches a disk.
set -euo pipefail
shopt -s extglob

preview=false
[[ ${1:-} == --preview ]] && preview=true

here="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
# Character widths and the logo's glyphs need a UTF-8 locale; the live
# system's console may start in C.
[[ ${LANG:-} == *UTF-8 ]] || export LANG=C.UTF-8
declare -A answers=()

# Glyphs and colors as SGR codes. The Linux console has 16 colors and a font
# (Terminus) without ━ ▸ □ or the logo's double lines, so there four colors are
# redefined as the same greys (console_setup) and the nearest glyphs are used.
console=false
[[ ${TERM:-} == linux ]] && console=true
readonly console
if $console; then
    readonly color_text=37 color_dim=90 color_faint=34 color_accent=97 color_danger=31
    # Reverse video swaps in a dim grey here; dark text on the light grey reads.
    readonly color_selected="30;47"
    readonly bar_glyph='█' current_marker='►' pending_marker='·' loader_glyph='·'
else
    readonly color_text="38;5;250" color_dim="38;5;243" color_faint="38;5;237" color_accent="38;5;255" color_danger="38;5;203"
    readonly color_selected="7;38;5;255"
    readonly bar_glyph='━' current_marker='▸' pending_marker='□' loader_glyph='•'
fi

mapfile -t logo <"$here/logo.txt"
# The console keeps only the logo's solid blocks; its font lacks the shadow.
if $console; then
    logo=("${logo[@]//[^█ ]/ }")
    while [[ -z ${logo[-1]// /} ]]; do unset 'logo[-1]'; done
fi
readonly logo
logo_width="$(printf '%s\n' "${logo[@]}" | wc -L)"
readonly logo_width

# The panel fits the logo with room around it; below it, a sidebar of steps
# and the question pane.
readonly padding=3 logo_margin=5 sidebar_width=23 tallest_content=18
readonly panel_width=$((logo_width + 2 * logo_margin + 2))
readonly pane_width=$((panel_width - 2 - sidebar_width - 1))
readonly inner_width=$((pane_width - 2 * padding))

readonly steps=(Keyboard Wi-Fi Disk Encryption You Computer Summary Install)

# What the current screen shows; screen() resets it, the widgets fill body.
# step 0 is the welcome screen, 8 the install and 9 its end.
step=0 title="" explanation="" footer=""
notes=() body=()

# Set by fit_panel from the terminal's height.
show_logo=true content_height=$tallest_content visible_options=9
# Set by draw: where the body's first line landed on the screen.
body_row=0 body_column=0
# The terminal size and panel placement last painted, in a file: the widgets
# paint from $(...) subshells, and a variable would forget their frames.
drawn_geometry_file="${TMPDIR:-/tmp}/workspace-ui-$$.geometry"

paint() { printf '\e[%sm%s\e[0m' "$1" "$2"; }
inverted() { printf '\e[%sm%s\e[0m' "$color_selected" "$1"; }
bold() { printf '\e[1;%sm%s\e[0m' "$color_accent" "$1"; }
repeat() { (($2 > 0)) && printf "$1%.0s" $(seq "$2"); }

visible_length() {
    local plain="${1//$'\e'\[*([0-9;])m/}"
    echo "${#plain}"
}

pad_to() {
    local text="$1" width="$2" length
    length="$(visible_length "$text")"
    printf '%s%*s' "$text" $((width > length ? width - length : 0)) ""
}

# pad_to into REPLY, for the redraw loop: a $(...) forks, and at ~0.4 ms a
# fork on the laptop a panel of them made every key lag by ~190 ms.
pad_reply() {
    local plain="${1//$'\e'\[*([0-9;])m/}"
    printf -v REPLY '%s%*s' "$1" $(($2 > ${#plain} ? $2 - ${#plain} : 0)) ""
}

# The panel keeps one height on every screen, so nothing shifts while
# stepping through. A short terminal gets fewer content rows, then no logo.
fit_panel() {
    local rows around_content
    rows="$(tput lines </dev/tty)"
    around_content=$((${#logo[@]} + 7))
    show_logo=true
    ((rows < around_content + 10)) && { show_logo=false; around_content=4; }
    content_height=$((rows - around_content))
    ((content_height > tallest_content)) && content_height=$tallest_content
    # A top margin, the title, up to three lines of explanation, a gap, the
    # list's label and a bottom margin as tall as the top one.
    visible_options=$((content_height - 8))
    ((visible_options < 3)) && visible_options=3
    return 0
}

# Segments across the given width: done ones in white, the rest faint.
progress_bar() {
    local bar_width="$1" done="$2" total="$3"
    local index width bar=""
    for index in $(seq "$total"); do
        # Each segment ends where its share of the width (gaps included) ends,
        # so the leftover columns spread out and the bar ends on the edge.
        width=$(((index * (bar_width + 1)) / total - ((index - 1) * (bar_width + 1)) / total - 1))
        if ((index <= done)); then
            bar+="$(paint $color_accent "$(repeat "$bar_glyph" "$width")")"
        else
            bar+="$(paint $color_faint "$(repeat "$bar_glyph" "$width")")"
        fi
        ((index < total)) && bar+=" "
    done
    echo "$bar"
}

# A pane row that starts one column early, in the pane's margin: a highlighted
# option's block, so the option's text stays on the column of its label.
readonly outdent=$'\x1e'

# The steps: done ones marked ■, the current one and the rest with their markers.
sidebar_rows() {
    local index number
    # The empty row under the divider, plus the divider's own lower half,
    # match the three columns of side margin: a cell is twice as tall as wide.
    echo
    for index in "${!steps[@]}"; do
        number=$((index + 1))
        if ((number < step)); then
            echo "$(paint $color_text "■") $(paint $color_dim "$(printf '%02d  %s' "$number" "${steps[index]^^}")")"
        elif ((number == step)); then
            bold "$current_marker $(printf '%02d  %s' "$number" "${steps[index]^^}")"
            echo
        else
            paint $color_faint "$pending_marker $(printf '%02d  %s' "$number" "${steps[index]^^}")"
            echo
        fi
    done
}

pane_rows() {
    local line
    echo
    bold "$title"
    echo
    if [[ -n $explanation ]]; then
        while IFS= read -r line; do
            paint $color_dim "$line"
            echo
        done < <(fold -s -w "$inner_width" <<<"$explanation" | sed 's/ *$//')
    fi
    echo
    for line in "${notes[@]}" "${body[@]}"; do echo "$line"; done
}

release_name() {
    if $preview; then
        echo PREVIEW
    else
        # Release tags only, the one install.sh installs; the bundle also holds archive/* tags.
        git bundle list-heads /root/dotfiles.bundle 2>/dev/null | awk -F/ '$0 ~ /refs\/tags\/[0-9]/ { print $NF }' | sort -V | tail -1
    fi
}
release="$(release_name)"
readonly release

network_state() {
    if $preview || ip route show default 2>/dev/null | grep -q .; then echo ONLINE; else echo OFFLINE; fi
}

# A logo row with its solid blocks drawn as reverse-video spaces: a cell's
# background always fills the whole cell, while a █ glyph can fall a pixel
# short of it and leave a grid of seams across the letters (kmscon at most sizes).
logo_row() {
    local line="$1" solid=$'\e[7m' plain=$'\e[27m' row="" char previous=""
    local index
    for ((index = 0; index < ${#line}; index++)); do
        char="${line:index:1}"
        if [[ $char == "█" ]]; then
            [[ $previous == "█" ]] || row+="$solid"
            row+=" "
        else
            [[ $previous == "█" ]] && row+="$plain"
            row+="$char"
        fi
        previous="$char"
    done
    [[ $previous == "█" ]] && row+="$plain"
    paint "$color_accent" "$row"
}

# A row of the panel: the left border, the text after a margin, the right one.
full_row() {
    printf '%s%*s%s%*s%s' "$(paint $color_faint "│")" "$padding" "" \
        "$(pad_to "$1" $((panel_width - 2 - 2 * padding)))" "$padding" "" "$(paint $color_faint "│")"
}

# A resize redraws through the WINCH trap, which can fire in the middle of a
# draw; a nested draw would paint the new size and the outer one would then
# repaint the stale one over it. A resize mid-draw only flags the draw to run
# again with the new size.
drawing=false resized=false
# The rows above the sidebar never change; built on the first draw.
header_with_logo=() header_plain=()

on_resize() {
    if $drawing; then
        resized=true
    else
        draw
    fi
}

draw() {
    drawing=true
    resized=false
    paint_panel
    while $resized; do
        resized=false
        paint_panel
    done
    drawing=false
}

# Paints the whole panel, centered, straight to the terminal: the widgets run
# inside $(...) to return their answer, so stdout is not the screen.
paint_panel() {
    local columns rows left line index meta
    fit_panel
    columns="$(tput cols </dev/tty)"
    rows="$(tput lines </dev/tty)"
    left=$((columns > panel_width ? (columns - panel_width) / 2 : 0))
    local -a out=() sidebar pane
    local border=$'\e['"${color_faint}m│"$'\e[0m'
    mapfile -t sidebar < <(sidebar_rows)
    mapfile -t pane < <(pane_rows)

    if $show_logo; then
        if ((${#header_with_logo[@]} == 0)); then
            header_with_logo+=("$(paint $color_faint "┌$(repeat '─' $((panel_width - 2)))┐")" "$(full_row "")")
            for line in "${logo[@]}"; do
                header_with_logo+=("$(full_row "$(printf '%*s' $((logo_margin - padding)) "")$(logo_row "$line")")")
            done
            header_with_logo+=("$(full_row "")" "$(paint $color_faint "├$(repeat '─' "$sidebar_width")┬$(repeat '─' "$pane_width")┤")")
        fi
        out+=("${header_with_logo[@]}")
    else
        ((${#header_plain[@]})) || header_plain=("$(paint $color_faint "┌$(repeat '─' "$sidebar_width")┬$(repeat '─' "$pane_width")┐")")
        out+=("${header_plain[@]}")
    fi
    local top=$(((rows - (${#out[@]} + content_height + 3)) / 2))
    ((top < 0)) && top=0
    body_row=$((top + 1 + ${#out[@]} + ${#pane[@]} - ${#body[@]}))
    body_column=$((left + 1 + 1 + sidebar_width + 1 + padding))
    for index in $(seq 0 $((content_height - 1))); do
        local cell="${pane[index]:-}" pane_margin=$padding
        if [[ $cell == "$outdent"* ]]; then
            cell="${cell#"$outdent"}"
            pane_margin=$((padding - 1))
        fi
        local side_cell
        pad_reply "${sidebar[index]:-}" $((sidebar_width - padding))
        side_cell="$REPLY"
        pad_reply "$cell" $((pane_width - pane_margin))
        printf -v line '%s%*s%s%s%*s%s%s' "$border" "$padding" "" "$side_cell" "$border" "$pane_margin" "" "$REPLY" "$border"
        out+=("$line")
    done
    out+=("$(paint $color_faint "├$(repeat '─' "$sidebar_width")┴$(repeat '─' "$pane_width")┤")")
    meta="$release · $(network_state)"
    out+=("$(full_row "$(pad_to "$footer" $((panel_width - 2 - 2 * padding - ${#meta})))$(paint $color_faint "$meta")")")
    out+=("$(paint $color_faint "└$(repeat '─' $((panel_width - 2)))┘")")

    # One write that paints over the last frame: clearing first showed as a
    # flash of empty screen on every key. Every row spans the full panel, so
    # only a panel that moved or changed height leaves old cells to clear.
    local frame="" geometry="$columns $rows $top $left ${#out[@]}"
    [[ -f $drawn_geometry_file && $geometry == "$(<"$drawn_geometry_file")" ]] || frame=$'\e[H\e[2J'
    for index in "${!out[@]}"; do
        frame+=$'\e['"$((top + 1 + index));$((left + 1))H${out[index]}"
    done
    printf '%s' "$frame" >/dev/tty
    printf '%s' "$geometry" >"$drawn_geometry_file"
}

# Rewrites one body line in place, for animation: a full draw clears the
# screen and would flicker.
redraw_body_line() {
    printf '\e[%d;%dH%s' $((body_row + $1)) "$body_column" "$(pad_to "$2" "$inner_width")" >/dev/tty
}

screen() {
    step="$1" title="$2" explanation="$3"
    notes=() body=() footer=""
}

# Key hints along the bottom: "key:action" pairs, keys bright, actions dim.
hints() {
    local hint text=""
    for hint in "$@"; do
        text+="$(paint $color_text "${hint%%:*}") $(paint $color_dim "${hint#*:}")   "
    done
    footer="$text"
}

# Sets key to up, down, enter, escape, backspace or char (the character goes
# in typed). Reads the terminal, not stdin, which may be a list of options.
read_key() {
    local char="" rest
    # Subshells reset traps, and the widgets read keys from $(...).
    trap on_resize WINCH
    # A resize interrupts read to run the WINCH redraw, and an interrupted read
    # returns no key, which would count as Enter: read again. Any other failure
    # means the terminal is gone.
    until IFS= read -rsn1 char </dev/tty; do
        (($? > 128)) || exit 1
    done
    case $char in
    $'\e')
        if IFS= read -rsn2 -t 0.02 rest </dev/tty; then
            case $rest in
            '[A' | OA) key=up ;;
            '[B' | OB) key=down ;;
            *) key=other ;;
            esac
        else
            key=escape
        fi
        ;;
    '') key=enter ;;
    $'\x7f' | $'\b') key=backspace ;;
    *) key=char typed="$char" ;;
    esac
}

back_hint() {
    ((step > 0)) && echo "ESC:BACK"
}

# A list in the pane. Options are "label:value" lines on stdin; prints the
# chosen value. --tab allows colons in labels such as network names.
choose() {
    local header="$1" initial="${2:-}" search=false delimiter=: value
    [[ ${3:-} == --search ]] && search=true
    [[ ${3:-} == --tab ]] && delimiter=$'\t'
    local -a labels=() values=() matches=()
    local entry cursor=0 offset=0 filter="" index row_width=$((inner_width * 3 / 5))
    while IFS= read -r entry; do
        labels+=("${entry%%"$delimiter"*}")
        value=${entry#*"$delimiter"}
        values+=("$value")
        [[ -n $initial && $value == "$initial" ]] && cursor=$((${#values[@]} - 1))
    done
    # shellcheck disable=SC2046 # back_hint prints nothing or one word
    if $search; then hints "TYPE:SEARCH" "↑↓:MOVE" "ENTER:SELECT" $(back_hint); else hints "↑↓:MOVE" "ENTER:SELECT" $(back_hint); fi
    while true; do
        fit_panel
        matches=()
        for index in "${!labels[@]}"; do
            [[ -z $filter || ${labels[index],,} == *"${filter,,}"* ]] && matches+=("$index")
        done
        ((cursor >= ${#matches[@]})) && cursor=$((${#matches[@]} > 0 ? ${#matches[@]} - 1 : 0))
        ((cursor < offset)) && offset=$cursor
        ((cursor >= offset + visible_options)) && offset=$((cursor - visible_options + 1))

        local heading position=""
        heading="$(paint $color_dim "${header^^}")${filter:+   $(paint $color_text "$filter")}"
        if ((${#matches[@]} > visible_options)); then
            position="$((offset + 1))–$((offset + visible_options < ${#matches[@]} ? offset + visible_options : ${#matches[@]})) / ${#matches[@]}"
        fi
        body=("$(pad_to "$heading" $((inner_width - ${#position})))$(paint $color_faint "$position")")
        for index in "${matches[@]:offset:visible_options}"; do
            if [[ $index == "${matches[cursor]:-}" ]]; then
                body+=("$outdent$(inverted " $(pad_to "${labels[index]}" "$row_width") ")")
            else
                body+=("$(paint $color_dim "${labels[index]}")")
            fi
        done
        draw

        read_key
        case $key in
        up) ((cursor > 0)) && cursor=$((cursor - 1)) ;;
        down) ((cursor < ${#matches[@]} - 1)) && cursor=$((cursor + 1)) ;;
        enter) ((${#matches[@]})) && { echo "${values[matches[cursor]]}"; return 0; } ;;
        escape) ((step > 0)) && return 1 ;;
        backspace) filter="${filter%?}" ;;
        char) $search && filter+="$typed" ;;
        esac
    done
}

# A text field in the pane; prints what was typed. --secret shows dots,
# --value <text> starts the field with text.
ask() {
    local label="$1" secret=false value="" shown field_width=$((inner_width * 3 / 5))
    shift
    while (($#)); do
        case $1 in
        --secret) secret=true ;;
        --value) value="$2" && shift ;;
        esac
        shift
    done
    hints "ENTER:CONFIRM" "ESC:BACK"
    while true; do
        shown="$value"
        if $secret && [[ -n $value ]]; then shown="$(repeat '•' ${#value})"; fi
        body=(
            "$(paint $color_dim "${label^^}")"
            "$(bold "$shown")$(inverted " ")"
            "$(paint $color_faint "$(repeat '─' "$field_width")")"
        )
        draw
        read_key
        case $key in
        enter) echo "$value"; return 0 ;;
        escape) return 1 ;;
        backspace) value="${value%?}" ;;
        char) value+="$typed" ;;
        esac
    done
}

pause() {
    hints "${1:-ANY KEY}:${2:-CONTINUE}"
    draw
    read_key
}

# Shows a problem above the current screen's widget.
warn() {
    notes=("$(paint $color_danger "$1")" "")
}

# Label and value rows joined by a tree, as in "├ LANGUAGE   English (US)".
tree() {
    local -a rows=("$@")
    local index branch
    for index in "${!rows[@]}"; do
        branch="├"
        ((index == ${#rows[@]} - 1)) && branch="└"
        body+=("$(paint $color_faint "$branch") $(paint $color_dim "$(printf '%-12s' "${rows[index]%%:*}")")$(paint $color_text "${rows[index]#*:}")")
    done
}

# The label a "label:value" list shows for a value; a value missing from the
# list (a keymap picked under Other…) is its own label.
label_of() {
    local label
    label="$(awk -F: -v value="$2" '$2 == value { print $1 }' < <("$1"))"
    echo "${label:-$2}"
}

languages() {
    cat <<'LIST'
English (US):en_US.UTF-8 us
English (UK):en_GB.UTF-8 uk
Français (Canada):fr_CA.UTF-8 cf
Français:fr_FR.UTF-8 fr
Deutsch:de_DE.UTF-8 de
Español:es_ES.UTF-8 es
Italiano:it_IT.UTF-8 it
Português (Brasil):pt_BR.UTF-8 br-abnt2
LIST
}

keyboards() {
    cat <<'LIST'
US:us
UK:uk
Canadian French:cf
French:fr
German:de
Spanish:es
Italian:it
Brazilian:br-abnt2
Other…:other
LIST
}

screen_language() {
    screen 0 "Install Workspace" "Takes a few minutes. Nothing changes on this computer until you confirm."
    local choice
    # The diskless boot test provides this port only in its guest.
    if [[ -c /dev/virtio-ports/workspace.test ]]; then
        echo installer-ready >/dev/virtio-ports/workspace.test || true
    fi
    choice="$(languages | choose "Language" "${answers[LOCALE]:-en_US.UTF-8} ${answers[KEYMAP]:-us}")" || return 1
    answers[LOCALE]="${choice% *}"
    answers[KEYMAP]="${choice#* }"
}

screen_keyboard() {
    screen 1 "Keyboard" "Pick the layout printed on your keyboard."
    local keymap
    keymap="$(keyboards | choose "Layout" "${answers[KEYMAP]}")" || return 1
    if [[ $keymap == other ]]; then
        screen 1 "Keyboard" "Type part of a layout name, like ch or dvorak."
        keymap="$(localectl list-keymaps | sed 's/.*/&:&/' | choose "Layout" "" --search)" || return 1
    fi
    answers[KEYMAP]="$keymap"
    $preview || loadkeys "$keymap" >/dev/null 2>&1 || true
}

wired_connection() {
    $preview && return 1
    ip -o link show up | grep -v ' lo:' | grep -q 'state UP' &&
        ! compgen -G '/sys/class/net/wl*' >/dev/null
}

wifi_device() {
    basename "$(compgen -G '/sys/class/net/wl*' | sed -n 1p)"
}

# "name<TAB>security" per network, as iwctl lists them (strongest first).
wifi_networks() {
    if $preview; then
        printf '%s\t%s\n' "Home" psk "Home-5G" psk "Café Central" open "NETGEAR-5G" psk
        return
    fi
    local device
    device="$(wifi_device)"
    [[ -n $device ]] || return 0
    iwctl station "$device" scan >/dev/null 2>&1 || true
    sleep 2
    iwctl station "$device" get-networks | sed 's/\x1b\[[0-9;]*m//g' | tail -n +5 |
        sed -E 's/^[[:space:]]*>?[[:space:]]*(.*[^[:space:]])[[:space:]]+(psk|open|8021x|wep)[[:space:]].*$/\1\t\2/;t;d'
}

screen_wifi() {
    screen 2 "Wi-Fi" "Workspace installs without a network. Connect now to start the new system online."
    if wired_connection; then
        body=("$(paint $color_text "Connected by cable.")")
        draw
        sleep 1
        return 0
    fi
    local networks network security password=""
    networks="$(wifi_networks)" || networks=""
    network="$(
        {
            awk -F'\t' 'NF == 2 && length($1) { printf "%-22s%s\t%s\n", $1, ($2 == "open" ? "open" : "secured"), $1 }' <<<"$networks"
            printf 'Skip, install offline\t\n'
        } | choose "Networks" "${answers[WIFI]:-}" --tab
    )" || return 1
    if [[ -z $network ]]; then
        unset 'answers[WIFI]'
        return 0
    fi
    security="$(awk -F'\t' -v name="$network" '$1 == name { print $2 }' <<<"$networks")"
    if [[ $security != open ]]; then
        password="$(ask "Password for $network" --secret)" || return 1
    fi
    if ! $preview; then
        body=("$(paint $color_text "Connecting to $network…")")
        draw
        if ! iwctl ${password:+--passphrase "$password"} station "$(wifi_device)" connect "$network" >/dev/null 2>&1; then
            screen 2 "Wi-Fi" "Could not connect to $network. Check the password and try again."
            pause
            screen_wifi
            return
        fi
    fi
    answers[WIFI]="$network"
}

# "path<TAB>model<TAB>size" per disk the system can be installed on; the USB
# stick the installer runs from is left out.
install_disks() {
    if $preview; then
        printf '%s\t%s\t%s\n' /dev/nvme0n1 "WD_BLACK SN770 1TB" "931.5 GB" /dev/sda "Samsung SSD 870 EVO" "465.8 GB"
        return
    fi
    local boot_disk
    boot_disk="$(lsblk -no PKNAME "$(findmnt -no SOURCE /run/archiso/bootmnt 2>/dev/null)" 2>/dev/null || true)"
    # The size floor drops what lsblk also calls a disk but nothing installs on:
    # floppy drives, eMMC boot areas, card readers with no card.
    lsblk -bdpno NAME,TYPE,SIZE,MODEL | awk -v boot="/dev/$boot_disk" -v minimum=$((16 * 1024 ** 3)) '
        $2 == "disk" && $1 != boot && $3 >= minimum {
            model = ""; for (i = 4; i <= NF; i++) model = model (i > 4 ? " " : "") $i
            printf "%s\t%s\t%.1f GB\n", $1, (model == "" ? $1 : model), $3 / 1024 ^ 3
        }'
}

disk_field() {
    awk -F'\t' -v disk="$1" -v field="$2" '$1 == disk { print $field }' < <(install_disks)
}

screen_disk() {
    local disks disk confirmation
    while ! disks="$(install_disks)" || [[ -z $disks ]]; do
        screen 3 "No installation disk found" "Connect a disk with at least 16 GiB of space. The installer drive is excluded."
        hints "ENTER:RESCAN" "ESC:BACK"
        draw
        read_key
        [[ $key == escape ]] && return 1
    done
    screen 3 "Disk" "Workspace takes the whole disk. There is no dual boot."
    disk="$(awk -F'\t' '{ printf "%-22s%s\t%s\n", $2, $3, $1 }' <<<"$disks" | choose "Install on" "${answers[DISK]:-}" --tab)" || return 1
    screen 3 "Erase this disk?" ""
    tree "MODEL:$(disk_field "$disk" 2)" "SIZE:$(disk_field "$disk" 3)" "DEVICE:$disk"
    notes=("${body[@]}" "" "$(paint $color_danger "Every file, partition and system on it is deleted.")" "")
    body=()
    confirmation="$(ask "Type ERASE to continue")" || return 1
    [[ $confirmation == ERASE ]] || { screen_disk; return; }
    answers[DISK]="$disk"
}

screen_encryption() {
    screen 4 "Encryption" "Encryption locks the disk with your password. Without it, anyone holding this computer can read its files."
    local choice
    choice="$(
        printf '%s\n' "Encrypt the disk (recommended):yes" "Don't encrypt:no" |
            choose "Protect this disk" "${answers[ENCRYPT]:-yes}"
    )" || return 1
    answers[ENCRYPT]="$choice"
}

screen_user() {
    local explanation="The account you use every day, with sudo for admin commands."
    [[ ${answers[ENCRYPT]} == yes ]] && explanation+=" Its password also unlocks the disk at every start and cannot be recovered."
    screen 5 "You" "$explanation"
    local name username password confirmation
    name="$(ask "Full name" --value "${answers[FULLNAME]:-}")" || return 1
    [[ -n $name ]] || { screen_user; return; }
    username="${answers[USERNAME]:-$(echo "${name%% *}" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9_-')}"
    while true; do
        username="$(ask "Username" --value "$username")" || return 1
        [[ $username =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] && break
        warn "Lowercase letters, digits, - and _ only, starting with a letter."
    done
    notes=()
    while true; do
        password="$(ask "Password" --secret)" || return 1
        if [[ -z $password ]]; then warn "The password cannot be empty."; continue; fi
        confirmation="$(ask "Password again" --secret)" || return 1
        [[ $password == "$confirmation" ]] && break
        warn "The two passwords do not match. Try again."
    done
    answers[FULLNAME]="$name" answers[USERNAME]="$username" answers[PASSWORD]="$password"
}

machine_role() {
    if compgen -G '/sys/class/power_supply/BAT*' >/dev/null; then echo laptop; else echo workstation; fi
}

screen_computer() {
    screen 6 "This computer" "Its name on the network and in the terminal prompt."
    local name
    while true; do
        name="$(ask "Computer name" --value "${answers[HOSTNAME]:-$(machine_role)}")" || return 1
        [[ $name =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,62})$ ]] && break
        warn "Letters, digits and - only."
    done
    answers[HOSTNAME]="$name"
}

# The timezone from the network when it is up, otherwise asked.
find_timezone() {
    $preview && { echo "Europe/Paris"; return; }
    curl -fsS --max-time 4 'https://ipapi.co/timezone' 2>/dev/null | grep -x '[A-Za-z_]*/[A-Za-z_/+-]*' || true
}

screen_summary() {
    [[ -n ${answers[TIMEZONE]:-} ]] || answers[TIMEZONE]="$(find_timezone)"
    if [[ -z ${answers[TIMEZONE]} ]]; then
        screen 7 "Time zone" "Type a city or region, like Paris or Tokyo."
        answers[TIMEZONE]="$(timedatectl list-timezones | sed 's/.*/&:&/' | choose "Time zone" "" --search)" || return 1
    fi
    screen 7 "Ready to install" "Check everything once more. Install starts erasing the disk."
    tree "LANGUAGE:$(label_of languages "${answers[LOCALE]} ${answers[KEYMAP]}")" \
        "KEYBOARD:$(label_of keyboards "${answers[KEYMAP]}")" \
        "WI-FI:${answers[WIFI]:-offline}" \
        "DISK:$(disk_field "${answers[DISK]}" 2)" \
        "ENCRYPTION:$([[ ${answers[ENCRYPT]} == yes ]] && echo on || echo off)" \
        "USER:${answers[FULLNAME]} (${answers[USERNAME]})" \
        "COMPUTER:${answers[HOSTNAME]}" \
        "TIME ZONE:${answers[TIMEZONE]}"
    notes=("${body[@]}" "")
    body=()
    local choice
    choice="$(printf '%s\n' "Install:install" "Install with SSH (keys only):ssh" "Go back:back" | choose "Continue")" || return 1
    case $choice in
        install) answers[SSH]=off ;;
        ssh) answers[SSH]=keys ;;
        *) return 1 ;;
    esac
}

# The installer's steps as the user sees them, in order; install.sh's own step
# titles are matched to them by their first words.
readonly phases=(
    "Checking this computer"
    "Preparing the disk"
    "Unpacking Workspace"
    "Installing the system"
    "Configuring the system"
    "Installing apps"
    "Setting up your desktop"
    "Preparing the first start"
)

phase_of() {
    case $1 in
    "Checking"*) echo 0 ;;
    "Partitioning"* | "Creating btrfs"*) echo 1 ;;
    "Fetching"*) echo 2 ;;
    "Installing packages"*) echo 3 ;;
    "Configuring"*) echo 4 ;;
    "Installing AUR"*) echo 5 ;;
    "Installing the dotfiles"* | "Authorizing"*) echo 6 ;;
    "Building the initramfs"* | "Installing Limine"*) echo 7 ;;
    "Done"*) echo 8 ;;
    esac
}

install_log=/root/install.log

# The phase under way, then three dots that brighten in turn like the boot
# splash's loader, so a long phase never looks frozen.
current_phase_line() {
    local current="$1" frame="$2" index dots=""
    for index in 0 1 2; do
        case $(((frame - index + 4) % 4)) in
        0) dots+="$(paint $color_accent "$loader_glyph")" ;;
        1) dots+="$(paint $color_dim "$loader_glyph")" ;;
        *) dots+="$(paint $color_faint "$loader_glyph")" ;;
        esac
        ((index < 2)) && dots+=" "
    done
    echo "$(bold "$current_marker  ${phases[current]}")  $dots"
}

animate_phase() {
    local current="$1" frame="$2"
    ((current < ${#phases[@]})) && redraw_body_line $((2 + current)) "$(current_phase_line "$current" "$frame")"
    return 0
}

draw_install() {
    local current="$1" index percent=$(($1 * 100 / ${#phases[@]}))
    body=("$(progress_bar $((inner_width - 6)) "$current" ${#phases[@]})  $(bold "$(printf '%3d%%' "$percent")")" "")
    for index in "${!phases[@]}"; do
        if ((index < current)); then
            body+=("$(paint $color_text "■")  $(paint $color_dim "${phases[index]}")")
        elif ((index == current)); then
            body+=("$(current_phase_line "$current" 0)")
        else
            body+=("$(paint $color_faint "$pending_marker  ${phases[index]}")")
        fi
    done
    footer="$(paint $color_dim "LOG") $(paint $color_faint "$install_log")"
    draw
}

answers_file() {
    local key
    for key in LOCALE KEYMAP DISK ENCRYPT USERNAME PASSWORD HOSTNAME TIMEZONE; do
        printf '%s=%s\n' "$key" "${answers[$key]}"
    done
    printf 'SSH=%s\n' "${answers[SSH]:-off}"
    printf 'CONFIRM_WIPE=%s\nROLE=%s\n' "${answers[DISK]}" "$(machine_role)"
    printf 'DOTFILES_SOURCE=/root/dotfiles.bundle\nDOTFILES_ORIGIN=https://github.com/Genoux/workspace.git\n'
}

screen_install() {
    screen 8 "Installing Workspace" "Takes a few minutes. Keep the computer plugged in."
    local current=0 frame=0 line phase partial=""
    if $preview; then
        for current in "${!phases[@]}"; do
            draw_install "$current"
            for frame in 1 2 3 4 5 6 7 8; do sleep 0.3; animate_phase "$current" "$frame"; done
        done
        draw_install ${#phases[@]}
        return 0
    fi
    local answers_path=/root/answers
    (umask 077 && answers_file >"$answers_path")
    draw_install 0
    # A read that times out keeps what it got of the line so far in $line;
    # partial carries it into the next read, so no step line is split and lost.
    while :; do
        if IFS= read -r -t 0.3 line; then
            line="$partial$line" partial=""
            [[ $line == "==> "* ]] || continue
            phase="$(phase_of "${line#==> }")"
            [[ -n $phase ]] && ((phase > current)) && current=$phase && draw_install "$current"
        elif (($? > 128)); then
            partial+="$line" frame=$((frame + 1))
            animate_phase "$current" "$frame"
        else
            break
        fi
    done < <("$here/install.sh" "$answers_path" 2>&1 | tee "$install_log")
    rm -f "$answers_path"
    ((current == ${#phases[@]})) || install_failed
}

install_failed() {
    screen 8 "The install stopped" "Run the installer again to start over."
    local line reason
    # install.sh's die() writes "error: <reason>"; a command failing under
    # errexit writes none, and then the log tail alone has to explain it.
    reason="$(sed -n 's/^error: //p' "$install_log" | tail -n 1)"
    if [[ -n $reason ]]; then
        while IFS= read -r line; do body+=("$(paint $color_danger "$line")"); done < <(fold -s -w "$inner_width" <<<"$reason" | sed 's/ *$//')
        body+=("")
    fi
    # Tools color their own output, and those escapes would repaint the panel.
    while IFS= read -r line; do body+=("$(paint $color_dim "${line:0:inner_width}")"); done < <(
        grep -v -e '^error: ' -e '^[[:space:]]*$' "$install_log" | sed 's/\x1b\[[0-9;]*[A-Za-z]//g' | tail -n 5
    )
    pause "ENTER" "OPEN A SHELL"
    # 0 is the exit start.sh answers with a shell; any other restarts the installer.
    exit 0
}

screen_done() {
    local next_start="your desktop is ready"
    [[ ${answers[ENCRYPT]} == yes ]] && next_start="the disk asks for your password, then your desktop is ready"
    screen 9 "Workspace is installed" "Remove the USB stick, then restart: $next_start."
    tree "USER:${answers[USERNAME]}" "COMPUTER:${answers[HOSTNAME]}"
    if $preview; then
        pause "ANY KEY" "QUIT PREVIEW"
    else
        pause "ENTER" "RESTART"
        systemctl reboot
    fi
}

screens=(screen_language screen_keyboard screen_wifi screen_disk screen_encryption screen_user screen_computer screen_summary screen_install screen_done)

# On the Linux console: the greys the 16 colors stand for, and the largest
# Terminus size that still fits the panel.
console_setup() {
    local palette entry width height font
    palette=(0:101010 7:bcbcbc 8:767676 4:3a3a3a F:eeeeee 1:d75f5f)
    for entry in "${palette[@]}"; do printf '\e]P%s%s' "${entry%%:*}" "${entry#*:}" >/dev/tty; done
    IFS=, read -r width height </sys/class/graphics/fb0/virtual_size 2>/dev/null || return 0
    for font in 32:16 28:14 24:12 22:11 20:10 18:10 16:8; do
        if ((width / ${font#*:} >= panel_width + 4 && height / ${font%%:*} >= 33)); then
            setfont "ter-v${font%%:*}n" 2>/dev/null || true
            return 0
        fi
    done
}

# The EXIT trap. errexit ends the installer without a word and takes its screen
# with it; stderr goes to the journal (start.sh), so a crash says where it was.
restore_terminal() {
    local status=$?
    ((status == 0)) || echo "ui.sh stopped with $status at: $BASH_COMMAND" >&2
    rm -f "$drawn_geometry_file"
    stty echo </dev/tty
    printf '\e[0m\e[?25h\e[?1049l' >/dev/tty
}

main() {
    trap restore_terminal EXIT
    trap 'exit 130' INT
    trap on_resize WINCH
    $console && console_setup
    # Off for the whole run, not only inside each read -s: a key typed while a
    # screen redraws would otherwise be echoed at the cursor, password included.
    stty -echo </dev/tty
    printf '\e[?1049h\e[?25l' >/dev/tty
    local index=0
    while ((index < ${#screens[@]})); do
        if "${screens[index]}"; then
            index=$((index + 1))
        elif ((index > 0)); then
            index=$((index - 1))
        fi
    done
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main
fi
