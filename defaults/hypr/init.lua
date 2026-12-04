local home = os.getenv("HOME")
local defaults = home .. "/.local/share/dotfiles/defaults/hypr"
local user = home .. "/.config/hypr"

-- Hyprland keeps one Lua state across reloads, so add the path only once.
if not package.path:find(defaults, 1, true) then
  package.path = defaults .. "/?.lua;" .. package.path
end

local defaultModules = {
  "env",
  "input",
  "misc",
  "animations",
  "keybindings",
  "windowrules",
  "themes.common",
  "themes.theme",
  "smart-gaps",
  "themes.colors",
  "autostart",
}

local function load(module)
  package.loaded[module] = nil
  require(module)
end

local function loadUserFile(name)
  local path = user .. "/" .. name .. ".lua"
  local file = io.open(path, "r")
  if file then
    file:close()
    dofile(path)
  end
end

-- gpu and monitors are generated per machine and must load before env.
loadUserFile("gpu")
loadUserFile("monitors")
for _, module in ipairs(defaultModules) do
  load(module)
end
loadUserFile("userprefs")

-- Permissions require a Hyprland restart after changes.
hl.permission({ binary = "/usr/(bin|local/bin)/grim", type = "screencopy", mode = "allow" })
hl.permission({ binary = "/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", type = "screencopy", mode = "allow" })
hl.permission({ binary = "/usr/(bin|local/bin)/hyprpm", type = "plugin", mode = "allow" })
