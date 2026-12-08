# The shell draws the wallpaper now and nothing starts awww; one still running
# from before the update holds a stale wallpaper layer until the next login.
systemctl --user stop awww-daemon.service 2>/dev/null || true
pkill -x awww-daemon || true
