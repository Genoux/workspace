-- Reads ~/.config/dotfiles/host.conf (KEY=value lines, lists space-separated).
local M = { values = {} }

local file = io.open(os.getenv("HOME") .. "/.config/dotfiles/host.conf", "r")
if file then
  for line in file:lines() do
    local key, value = line:match("^([%u_]+)=(.*)$")
    if key then
      M.values[key] = value
    end
  end
  file:close()
end

function M.hasFeature(name)
  for feature in (M.values.FEATURES or ""):gmatch("%S+") do
    if feature == name then
      return true
    end
  end
  return false
end

return M
