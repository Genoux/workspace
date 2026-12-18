set -euo pipefail

DOTFILES_PATH="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
DOTFILES_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
DOTFILES_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles"
# The one path every consumer (Hyprland, QuickShell, units, scripts) uses. It is
# a symlink so it works without environment variables: greetd starts Hyprland
# through start-hyprland, which never sees environment.d.
DOTFILES_LINK="${XDG_DATA_HOME:-$HOME/.local/share}/dotfiles"
DOTFILES_RELEASE="${XDG_DATA_HOME:-$HOME/.local/share}/dotfiles-release"
export DOTFILES_PATH DOTFILES_STATE DOTFILES_CONFIG DOTFILES_LINK DOTFILES_RELEASE

log_info() { printf '%s\n' "$*" >&2; }
log_warn() { printf 'warning: %s\n' "$*" >&2; }
die() {
    # shellcheck disable=SC2034 # read by dotfiles-update's EXIT trap
    DOTFILES_ERROR=$*
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# Held until the calling command exits; read-only commands never take it. A child
# of a lock holder (update calling apply, or exec'ing its second stage) inherits
# the open descriptor through DOTFILES_LOCK_FD instead of deadlocking on it.
acquire_lock() {
    if [[ -n ${DOTFILES_LOCK_FD:-} && -e /proc/self/fd/$DOTFILES_LOCK_FD ]]; then
        return 0
    fi
    mkdir -p "$DOTFILES_STATE"
    exec {DOTFILES_LOCK_FD}>"$DOTFILES_STATE/lock"
    flock -n "$DOTFILES_LOCK_FD" || die "another dotfiles command is running"
    export DOTFILES_LOCK_FD
}

# Asks for the password once, then keeps the timestamp fresh while this process
# lives, so long downloads and builds never stop at a second prompt. `sudo true`,
# not `sudo -v`: under verifypw=all, -v prompts even with NOPASSWD rules.
acquire_sudo() {
    [[ -n ${DOTFILES_SUDO_KEEPALIVE:-} ]] && return 0
    local -a sudo_args=()
    [[ ${WORKSPACE_GRAPHICAL_UPDATE:-} != 1 ]] || sudo_args+=(-A)
    sudo "${sudo_args[@]}" true || die "Administrator authentication failed or was cancelled"
    local owner=$$
    # Its own stdio: holding the caller's stdout would keep any reader of the
    # command's output (a pipe, the shell panel) waiting after it exits. It also
    # closes the inherited lock: a flock lives while any process holds the
    # descriptor, so a sleeping keepalive would block every command for a minute.
    (
        trap - EXIT INT
        [[ -z ${DOTFILES_LOCK_FD:-} ]] || exec {DOTFILES_LOCK_FD}>&-
        sleep_pid=""
        trap '[[ -z $sleep_pid ]] || kill "$sleep_pid" 2>/dev/null; exit 0' TERM
        while kill -0 "$owner" 2>/dev/null && sudo -n true 2>/dev/null; do
            sleep 60 &
            sleep_pid=$!
            wait "$sleep_pid"
        done
    ) </dev/null >/dev/null 2>&1 &
    DOTFILES_SUDO_KEEPALIVE=$!
    export DOTFILES_SUDO_KEEPALIVE
}

release_sudo() {
    [[ -n ${DOTFILES_SUDO_KEEPALIVE:-} ]] && kill "$DOTFILES_SUDO_KEEPALIVE" 2>/dev/null
    return 0
}

active_path() {
    [[ -L $DOTFILES_LINK ]] && readlink -f "$DOTFILES_LINK"
}

# The running Hyprland session, also from SSH or a TTY where the variable is
# unset. Prints nothing when no session runs.
hyprland_signature() {
    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        echo "$HYPRLAND_INSTANCE_SIGNATURE"
        return
    fi
    hyprctl instances -j 2>/dev/null | jq -r '.[0].instance // empty' 2>/dev/null || true
}

install_mode() {
    local target
    target="$(active_path)" || {
        echo none
        return
    }
    if [[ $target == "$(readlink -f "$DOTFILES_RELEASE")" ]]; then
        echo managed
    else
        echo dev
    fi
}

# The ISO's tag points to a flattened commit. Moving it to the upstream
# commit would leave the installed HEAD unnamed after the first check.
fetch_releases() {
    local checkout=$1 installed
    local -a refs=('refs/tags/*:refs/tags/*')
    if installed="$(git -C "$checkout" describe --tags --exact-match --match '[0-9]*' 2>/dev/null)"; then
        refs+=("^refs/tags/$installed")
    fi
    GIT_TERMINAL_PROMPT=0 git -C "$checkout" fetch --quiet --no-tags --force origin "${refs[@]}"
}

# Reads KEY=value files; the last occurrence wins. Prints nothing when the key
# or the file is absent.
conf_value() {
    local file="$1" wanted="$2" key value found=""
    [[ -f $file ]] || return 0
    while IFS='=' read -r key value; do
        if [[ $key == "$wanted" ]]; then found="$value"; fi
    done <"$file"
    [[ -z $found ]] || printf '%s\n' "$found"
}

host_value() {
    conf_value "$DOTFILES_CONFIG/host.conf" "$1"
}

host_has_feature() {
    [[ " $(host_value FEATURES) " == *" $1 "* ]]
}
