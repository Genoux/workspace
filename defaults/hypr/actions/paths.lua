local M = {}

M.home = os.getenv("HOME")
M.bin = M.home .. "/.local/share/dotfiles/bin"

M.scripts = {
  systemWallpaper = M.bin .. "/system-wallpaper",
  systemScreenrecord = M.bin .. "/system-screenrecord",
  systemScreenshot = M.bin .. "/system-screenshot",
}

function M.shellQuote(value)
  return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

return M
