hl.window_rule({ name = "xwayland-empty-nofocus", no_focus = true, match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false }, })

hl.window_rule({
  name = "xwayland-float-opaque",
  no_blur = true,
  opaque = true,
  border_size = 0,
  no_shadow = true,
  match = { xwayland = true, float = true },
})

hl.window_rule({
  name = "browser-empty-noblur",
  no_blur = true,
  match = { class = "^$", title = "^$" },
})

-- Rule opacity multiplies with decoration active_opacity unless overridden; web design needs true page colors
hl.window_rule({ name = "zen-opaque", opacity = "1.0 override 1.0 override", match = { class = "^(zen)$" } })

hl.window_rule({ name = "slack", float = true, size = "1200 800", match = { class = "^(slack)$" } })
hl.window_rule({ name = "nautilus", float = true, center = true, size = "(monitor_w*0.65) (monitor_h*0.65)", match = { class = "^(org.gnome.Nautilus)$" } })
hl.window_rule({ name = "file-picker-portal", float = true, size = "(monitor_w*0.6) (monitor_h*0.7)", center = true, match = { class = "^(xdg-desktop-portal-gtk)$" } })
hl.window_rule({ name = "modal-open", float = true, match = { title = "^(Open)$" } })
hl.window_rule({ name = "modal-choose-files", float = true, match = { title = "^(Choose Files)$" } })
hl.window_rule({ name = "modal-save-as", float = true, match = { title = "^(Save As)$" } })
hl.window_rule({ name = "modal-confirm-replace", float = true, match = { title = "^(Confirm to replace files)$" } })
hl.window_rule({ name = "modal-file-operation-progress", float = true, match = { title = "^(File Operation Progress)$" } })
hl.window_rule({ name = "calcurse", float = true, size = "1000 800", center = true, match = { title = "^(calcurse)$" } })
hl.window_rule({ name = "mpv", float = true, center = true, size = "(monitor_w*0.3) (monitor_h*0.3)", pin = true, match = { class = "^(mpv)$" } })
hl.window_rule({ name = "impala-wifi", float = true, center = true, size = "1024 700", match = { title = "^(impala)$" } })
hl.window_rule({ name = "ghostty-float", float = true, center = true, size = "1000 600", match = { class = "^(com\\.mitchellh\\.ghostty)$" } })
hl.window_rule({ name = "btop", float = true, center = true, size = "1024 600", match = { title = "^(btop)$" } })
hl.window_rule({ name = "battop", float = true, center = true, size = "1024 700", match = { title = "^(battop)$" } })
hl.window_rule({ name = "wthrr", float = true, center = true, size = "630 650", match = { title = "^(wthrr)$" } })
hl.window_rule({ name = "dotfiles-update", float = true, center = true, size = "900 600", match = { class = "^(tui\\.dotfiles-update)$" } })
hl.window_rule({ name = "telegram", float = true, center = true, size = "420 640", match = { class = "^(org.telegram.desktop)$" } })
hl.window_rule({ name = "gnome-calculator", float = true, center = true, size = "628 400", match = { class = "^(org.gnome.Calculator)$" } })
hl.window_rule({ name = "gnome-calendar", float = true, center = true, size = "1280 750", match = { class = "^(org.gnome.Calendar)$" } })
hl.window_rule({ name = "llm-usage", float = true, center = true, size = "1200 627", match = { class = "^(llm-usage)$" } })

hl.window_rule({
  name = "picture-in-picture",
  pin = true,
  float = true,
  size = "(monitor_w*0.25) (monitor_h*0.25)",
  move = "((monitor_w*1)-(monitor_w*0.255)) ((monitor_h*1)-(monitor_h*0.285))",
  match = { title = "^(Picture-in-Picture)$" },
})

hl.window_rule({
  name = "monotub-widget",
  opacity = "1.0 override 1.0 override",
  float = true,
  center = true,
  size = "560 220",
  border_size = 0,
  match = { class = "^(monotub)$" },
})

hl.window_rule({ name = "satty", size = "1280 800", center = true, float = true, match = { title = "^(satty)$" } })

hl.layer_rule({ name = "osd", animation = "fade", match = { namespace = "osd" } })
hl.layer_rule({ name = "layerrule-brightness-osd", blur = true, ignore_alpha = 0.0, blur_popups = true, animation = "fade", match = { namespace = "^(brightness-osd)$" } })
hl.layer_rule({ name = "layerrule-quickshell", blur = true, blur_popups = true, ignore_alpha = 0.1, animation = "fade", match = { namespace = "^(quickshell)$" } })
-- The shell asks for its own blur (ext-background-effect, GlassSurface.qml), shaped to its glass.
-- The island rests over the wallpaper strip it reserves: xray blurs only the
-- wallpaper, so a window sliding past during a workspace switch cannot bleed in.
hl.layer_rule({ name = "layerrule-quickshell-island", xray = true, match = { namespace = "^(quickshell-island)$" } })
hl.layer_rule({ name = "layerrule-quickshell-popover", no_anim = true, match = { namespace = "^(quickshell-popover)$" } })
hl.layer_rule({ name = "gtk4-layer-shell", blur = true, blur_popups = true, ignore_alpha = 0.1, match = { namespace = "gtk4-layer-shell" } })

hl.window_rule({ name = "claude-desktop", float = true, center = true, size = "1280 800", match = { class = "^(Claude|com\\.anthropic\\.claude-desktop)$" } })

hl.layer_rule({ name = "notifications", blur = true, blur_popups = true, ignore_alpha = 0.3, match = { namespace = "^(notifications)$" } })
hl.layer_rule({ name = "launcher-backdrop", no_anim = true, match = { namespace = "^(launcher-backdrop)$" } })
hl.layer_rule({ name = "launcher", no_anim = true, match = { namespace = "^(launcher)$" } })
-- Opaque, so no blur: a blurred layer fading out leaves a grey cast over windows.
hl.layer_rule({ name = "quickshell-overview", no_anim = true, match = { namespace = "^(quickshell-overview)$" } })
hl.layer_rule({ name = "component-gallery", blur = true, ignore_alpha = 0.3, no_anim = true, match = { namespace = "^(component-gallery)$" } })


hl.layer_rule({ name = "capture-preview", blur = true, ignore_alpha = 0.3, animation = "slide", match = { namespace = "^(capture-preview)$" } })
hl.window_rule({ name = "offhand-console", float = true, match = { class = "^(offhand-console)$" } })
hl.layer_rule({ name = "offhand-overlay", blur = true, blur_popups = true, ignore_alpha = 0.1, animation = "fade", match = { namespace = "^(offhand-overlay)$" } })

hl.window_rule({ name = "noted", float = true, center = true, size = "800 640", rounding = 18, border_size = 0, match = { class = "^(noted)$" } })
-- focus-noted: give Noted keyboard focus whenever its panel appears. Wayland
-- ignores the app's own focus request, and focus-follows-mouse would leave
-- typing in the window under the pointer.
hl.on("window.open", function(window)
  if window ~= nil and window.class == "noted" then
    hl.dispatch(hl.dsp.focus({ window = "class:^(noted)$" }))
  end
end)
