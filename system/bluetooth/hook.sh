# bluez has no main.conf.d drop-ins (checked on 5.87), so AutoEnable is set by a
# guarded in-place edit rather than by owning the whole vendor file: a full copy
# would freeze out every future bluez default.
conf="${TARGET_ROOT:-}/etc/bluetooth/main.conf"
[[ -f $conf ]] || exit 0
grep -q '^AutoEnable=true' "$conf" && exit 0

if grep -q '^#\?AutoEnable=' "$conf"; then
    sed -i 's/^#\?AutoEnable=.*/AutoEnable=true/' "$conf"
elif grep -q '^\[Policy\]' "$conf"; then
    sed -i '/^\[Policy\]/a AutoEnable=true' "$conf"
else
    printf '\n[Policy]\nAutoEnable=true\n' >>"$conf"
fi
# sed exits 0 even when it matched nothing, so check the end state.
grep -q '^AutoEnable=true' "$conf" || {
    echo "could not set AutoEnable=true in $conf" >&2
    exit 1
}
echo "bluetooth adapters now power on at boot"
