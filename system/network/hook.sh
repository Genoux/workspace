root="${TARGET_ROOT:-}"

# iwd addresses Wi-Fi itself; an old networkd file for wlan made both fight.
if [[ -f $root/etc/systemd/network/25-wireless.network ]]; then
    rm -f "$root/etc/systemd/network/25-wireless.network"
    echo "removed the stale 25-wireless.network"
fi

# Below acts on the running machine only.
[[ -z $root ]] || exit 0

stub=/run/systemd/resolve/stub-resolv.conf
# Only switch DNS to resolved once it answers, so a broken resolver never
# replaces a working resolv.conf.
if [[ $(readlink /etc/resolv.conf) != "$stub" ]] && timeout 5 resolvectl query archlinux.org &>/dev/null; then
    ln -sf "$stub" /etc/resolv.conf
    echo "resolv.conf now points at systemd-resolved"
fi

# Wake-on-LAN for the first wired interface. The .link file matches its MAC: a
# generic match would replace the default naming policy and could rename it.
interface="$(ip -o link show | awk -F': ' '$2 ~ /^(en|eth)/ { print $2; exit }')"
[[ -n $interface ]] && command -v ethtool >/dev/null || exit 0
supported="$(ethtool "$interface" 2>/dev/null | awk '/Supports Wake-on/ { print $3 }')"
[[ -n $supported && $supported != d ]] || exit 0
mac="$(cat "/sys/class/net/$interface/address")"
link="/etc/systemd/network/10-$interface.link"
wanted="$(printf '[Match]\nMACAddress=%s\n\n[Link]\nWakeOnLan=magic\n' "$mac")"
if [[ ! -f $link || $(<"$link") != "$wanted" ]]; then
    printf '%s\n' "$wanted" >"$link"
    ethtool -s "$interface" wol g 2>/dev/null || true
    echo "wake-on-LAN enabled for $interface"
fi
