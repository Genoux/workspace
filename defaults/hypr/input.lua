hl.config({
  input = {
    kb_layout = "us,ca",
    kb_variant = ",fr",
    kb_options = "",
    kb_model = "",
    kb_rules = "",

    repeat_delay = 250,
    repeat_rate = 35,
    off_window_axis_events = 2,

    follow_mouse = 1,
    -- libinput's neutral speed; tune per device in ~/.config/hypr/userprefs.lua.
    sensitivity = 0,

    touchpad = {
      natural_scroll = true,
      disable_while_typing = true,
      tap_to_click = true,
      drag_lock = false,
      scroll_factor = 1.0,
      middle_button_emulation = false,
      clickfinger_behavior = true,
    },
  },
})
