-- The cursor theme ships with mactahoe-icon-theme (aur.package) under this name.
local cursorSettings = {
  theme = "MacTahoe-dark-cursors",
  size = "24",
}

hl.env("XCURSOR_THEME", cursorSettings.theme)
hl.env("XCURSOR_SIZE", cursorSettings.size)
hl.env("HYPRCURSOR_SIZE", cursorSettings.size)

hl.on("hyprland.start", function()
  hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme " .. cursorSettings.theme)
  hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-size " .. cursorSettings.size)
  hl.exec_cmd("hyprctl setcursor " .. cursorSettings.theme .. " " .. cursorSettings.size)
end)
