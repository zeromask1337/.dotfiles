-- Omarchy 4.6 assigns ten workspaces to each physical display. When a KVM
-- disconnects the only screen, Hyprland briefly substitutes FALLBACK. Treating
-- that as a second display can change the original workspace IDs on return.
-- The stock monitor.removed hook reconciles again once FALLBACK is gone.
local reconcile = o.workspaces.reconcile
if reconcile then
  function o.workspaces.reconcile(added, gone)
    if added == "FALLBACK" or hl.get_monitor("FALLBACK") then
      return
    end
    return reconcile(added, gone)
  end
end

-- By monitor.removed the output has already lost its active workspace.
-- Remember the last real Space and let Hyprland finish moving the windows
-- before restoring keyboard focus. Never move a window out of a different Space.
local last
local function remember()
  local monitor = hl.get_active_monitor()
  if not monitor or not monitor.enabled or hl.get_monitor("FALLBACK") then
    return
  end
  local ws = monitor.active_workspace
  if ws and not ws.special and ws.id > 0 then
    last = { monitor = monitor.name, id = ws.id }
  end
end

hl.on("workspace.active", remember)
hl.on("monitor.focused", remember)
hl.on("config.reloaded", remember)
hl.on("hyprland.start", remember)
hl.on("monitor.added", function(monitor)
  if not monitor or not last or monitor.name ~= last.monitor or not hl.get_monitor("FALLBACK") then
    return
  end
  local saved = last
  hl.timer(function()
    local current = hl.get_active_monitor()
    if not current or current.name ~= saved.monitor or #hl.get_monitors() ~= 1 then
      return
    end
    local ws = hl.get_workspace(saved.id)
    if ws and ws.monitor and ws.monitor.name ~= current.name then
      return
    end
    hl.dispatch(hl.dsp.focus({ workspace = tostring(saved.id) }))
    local window = ws and ws.last_window
    if window and window.mapped and not window.hidden then
      hl.dispatch(hl.dsp.focus({ window = window }))
    end
    remember()
  end, { timeout = 100, type = "oneshot" })
end)

-- Cmd+Tab visits the most recent window of each app across normal Spaces.
-- Keep the order stable while Command is held, even though focus is changing.
local apps, index
hl.on("input.keyboard.key", function(code, _, state)
  if state == 0 and (code == 133 or code == 134) then -- Super_L / Super_R
    apps = nil
  end
end)

local function switch_app(step)
  if not apps then
    local windows = hl.get_windows()
    table.sort(windows, function(a, b) return a.focus_history_id < b.focus_history_id end)
    local seen = {}
    apps = {}
    for _, window in ipairs(windows) do
      local class = window.class
      if window.mapped and not window.hidden and window.accepts_input and window.workspace
          and not window.workspace.special and not seen[class] then
        seen[class] = true
        table.insert(apps, window)
      end
    end
    index = (hl.get_active_window() or step < 0) and 1 or 0
  end
  for _ = 1, #apps do
    index = (index - 1 + step) % #apps + 1
    local window = apps[index]
    if window.mapped and not window.hidden and window.workspace and not window.workspace.special then
      hl.dispatch(hl.dsp.focus({ window = window }))
      hl.dispatch(hl.dsp.window.bring_to_top())
      return
    end
  end
  apps = nil
end

-- Leave Alt+number unbound in games so they receive both press and release.
-- Register shortcuts separately so Omacast keeps its own submap.
hl.config({ binds = { allow_workspace_cycles = true } })
local function navigation(space_modifier)
  local function bind(keys, label, action)
    o.bind(keys, label, action, { dont_inhibit = true, allow_input_capture = true })
  end
  for slot = 1, 10 do
    bind(space_modifier .. " + code:" .. (9 + slot), "Switch to workspace " .. slot, o.workspaces.focus(slot))
  end
  bind("ALT + TAB", "Previous Space", hl.dsp.focus({ workspace = "previous_per_monitor" }))
  bind("CTRL + LEFT", "Space to the left", hl.dsp.focus({ workspace = "m-1" }))
  bind("CTRL + RIGHT", "Space to the right", hl.dsp.focus({ workspace = "m+1" }))
  bind("SUPER + TAB", "Next app", function() switch_app(1) end)
  bind("SUPER + SHIFT + TAB", "Previous app", function() switch_app(-1) end)
  bind("SUPER + CTRL + F", "Toggle full screen", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
end

return navigation
