# Boot modules (initramfs, plymouth) now apply only with BOOT=limine in host.conf.
# Installs made before the key existed get it here when Limine is the loader.
host_conf="$DOTFILES_CONFIG/host.conf"
[[ -f $host_conf ]] || exit 0
grep -q '^BOOT=' "$host_conf" && exit 0
command -v limine-mkinitcpio >/dev/null || exit 0
echo "BOOT=limine" >>"$host_conf"
