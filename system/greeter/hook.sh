# The greeter user (home /var/lib/greeter, group video) comes from greetd's own
# sysusers.d entry; this only prepares sysc-greet's state for it.
root="${TARGET_ROOT:-}"
home="$root/var/lib/greeter"

mkdir -p "$root/var/cache/sysc-greet" "$home/.cache/sysc-greet" "$home/Pictures/wallpapers" \
    "$root/usr/share/sysc-greet/wallpapers"

# The greeter rewrites its preferences whenever a session is picked, so they
# are seeded once, never replaced.
preferences="$home/.cache/sysc-greet/preferences"
if [[ ! -e $preferences ]]; then
    printf '{"theme":"Monochrome","background":"beams","border_style":"minimal","session":"Hyprland","username":"%s","ascii_index":0}\n' \
        "$TARGET_USER" >"$preferences"
    echo "seeded greeter preferences for $TARGET_USER"
fi

for wallpaper in "$DOTFILES_PATH"/assets/wallpapers/*; do
    destination="$root/usr/share/sysc-greet/wallpapers/$(basename "$wallpaper")"
    cmp -s "$wallpaper" "$destination" || cp "$wallpaper" "$destination"
done

# chroot resolves the greeter's ids inside the target when installing into /mnt.
chroot "${root:-/}" chown -R greeter:greeter /var/cache/sysc-greet /var/lib/greeter /usr/share/sysc-greet/wallpapers
chmod 755 "$home"
