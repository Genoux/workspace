local sessionEnvironment =
  "WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_DESKTOP XCURSOR_THEME XCURSOR_SIZE XCURSOR_PATH HYPRCURSOR_SIZE GBM_BACKEND __GLX_VENDOR_LIBRARY_NAME LIBVA_DRIVER_NAME WLR_DRM_DEVICES WLR_RENDER_DRM_DEVICE WLR_NO_HARDWARE_CURSORS WEATHER_CITY"

local desktopServices = {
  "awww-daemon.service",
  "hypridle.service",
}

local portalServices = {
  "xdg-desktop-portal.service",
  "xdg-desktop-portal-hyprland.service",
  "xdg-desktop-portal-gtk.service",
}

local startupCommands = {
  "quickshell -n",
  "/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1",
  -- hyprpm reports "outdated headers" even without -n until the first
  -- `dotfiles update` builds the plugins, which a fresh install has not run.
  "test -d /var/cache/hyprpm/$USER && hyprpm reload -n",
  "gsettings set org.gnome.desktop.wm.preferences button-layout ':'",
  "xdg-settings set default-web-browser firefox.desktop",
  "system-wallpaper --restore",
  "system-bluetooth-reconnect",
  "wl-paste -p --watch wl-copy -pc",
  "system-clipboard watch",
  -- Noted waits hidden so SUPER+Z opens it instantly.
  "app2unit -- " .. os.getenv("HOME") .. "/.local/bin/noted --hidden",
}

hl.on("hyprland.start", function()
  hl.exec_cmd(table.concat({
    "dbus-update-activation-environment --systemd " .. sessionEnvironment,
    "systemctl --user import-environment " .. sessionEnvironment,
    "systemctl --user reset-failed "
      .. table.concat(portalServices, " ")
      .. " "
      .. table.concat(desktopServices, " "),
    "systemctl --user start "
      .. table.concat(portalServices, " ")
      .. " || true",
    "systemctl --user start " .. table.concat(desktopServices, " "),
  }, "; "))

  for _, command in ipairs(startupCommands) do
    hl.exec_cmd(command)
  end

  -- Restore first, then the save daemon; both self-guard (restore aborts on a
  -- populated session, daemon waits 90s) so neither needs a marker file.
  hl.exec_cmd("sleep 8; hypr-session-restore restore")
  hl.exec_cmd("hypr-session-restore daemon")
end)

hl.on("hyprland.shutdown", function()
  hl.exec_cmd(
    "systemctl --user stop "
      .. table.concat(desktopServices, " ")
      .. " "
      .. table.concat(portalServices, " ")
  )
end)
