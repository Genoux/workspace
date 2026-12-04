# snapper keeps its config in /etc/snapper/configs; create-config also makes the
# /.snapshots subvolume. Only the number limits are tuned: hourly timeline
# snapshots would bury the update ones.
command -v snapper >/dev/null || exit 0
[[ -z ${TARGET_ROOT:-} ]] || exit 0
if ! snapper -c root get-config &>/dev/null; then
    snapper -c root create-config /
    echo "created the snapper config for /"
fi
settings=(TIMELINE_CREATE=no NUMBER_LIMIT=20 NUMBER_LIMIT_IMPORTANT=10)
for setting in "${settings[@]}"; do
    current="$(snapper -c root get-config --columns key,value | awk -F'[|│]' -v key="${setting%%=*}" '{ gsub(/ /, "") } $1 == key { print $2 }')"
    [[ $current == "${setting#*=}" ]] && continue
    snapper -c root set-config "${settings[@]}"
    echo "set snapper limits: ${settings[*]}"
    break
done
