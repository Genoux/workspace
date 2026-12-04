local M = {}

local function closeVisibleSpecialWorkspaces()
  for _, monitor in ipairs(hl.get_monitors()) do
    local specialWorkspace = monitor.active_special_workspace
    if specialWorkspace ~= nil then
      local specialName = specialWorkspace.name:gsub("^special:", "")
      if specialName == "special" then
        hl.dispatch(hl.dsp.workspace.toggle_special())
      else
        hl.dispatch(hl.dsp.workspace.toggle_special(specialName))
      end
    end
  end
end

function M.closeVisibleSpecial()
  closeVisibleSpecialWorkspaces()
end

function M.focus(workspace)
  hl.dispatch(hl.dsp.focus({ workspace = workspace }))
end

function M.switch(workspace)
  M.focus(workspace)
  closeVisibleSpecialWorkspaces()
end

-- The QuickShell workspace overview zooms into the target itself, so the
-- switch underneath must not animate. Disabling animations only around the
-- switch still let the slide play afterwards, so they stay off
-- until the overview's zoom has finished and it calls resumeAnimations.
-- A config reload restores them on its own if the shell dies in between.
local suspendedAnimations = nil

function M.suspendAnimations()
  if suspendedAnimations == nil then
    suspendedAnimations = hl.get_config("animations.enabled")
  end
  hl.config({ animations = { enabled = false } })
end

function M.resumeAnimations()
  if suspendedAnimations == nil then
    return
  end
  hl.config({ animations = { enabled = suspendedAnimations } })
  suspendedAnimations = nil
end

return M
