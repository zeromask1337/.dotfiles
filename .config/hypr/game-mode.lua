-- Protect in-game shortcuts in windowed, borderless and fullscreen games.
-- Insert overrides automatic mode for just the focused window.
local navigation = require("hypr.spaces")
local overrides = {}

local function automatic(window)
  local class = window.class or ""
  return o.has_tag(window, "game") or class:match("^steam_app_%d+$") or class:match("^gamescope")
end

local function sync()
  local submap = hl.get_current_submap()
  if submap ~= "" and submap ~= "game" then
    return -- Omacast owns its submap until it closes.
  end

  local window = hl.get_active_window()
  local enabled = window and overrides[window.stable_id]
  if enabled == nil then
    enabled = window and automatic(window)
  end
  if enabled and submap ~= "game" then
    hl.dispatch(hl.dsp.submap("game"))
  elseif not enabled and submap == "game" then
    hl.dispatch(hl.dsp.submap("reset"))
  end
end

local function toggle()
  local window = hl.get_active_window()
  if window then
    overrides[window.stable_id] = hl.get_current_submap() ~= "game"
  end
  sync()
  local state = hl.get_current_submap() == "game" and "on" or "off"
  hl.exec_cmd("notify-send -t 1500 -a 'Game mode' 'Game mode " .. state .. "'")
end

local function bind_toggle()
  o.bind("Insert", "Toggle game mode for this window", toggle, { dont_inhibit = true, allow_input_capture = true })
end

bind_toggle()
hl.define_submap("game", function()
  bind_toggle()
  navigation("SUPER")
  o.bind("SUPER + Q", "Close window", hl.dsp.window.close(), { dont_inhibit = true, allow_input_capture = true })

  o.bind("XF86AudioRaiseVolume", nil, { audio = "raise" }, { locked = true, repeating = true })
  o.bind("XF86AudioLowerVolume", nil, { audio = "lower" }, { locked = true, repeating = true })
  o.bind("XF86AudioMute", nil, { audio = "mute-toggle" }, { locked = true })
  o.bind("XF86MonBrightnessUp", nil, { brightness = "raise" }, { locked = true, repeating = true })
  o.bind("XF86MonBrightnessDown", nil, { brightness = "lower" }, { locked = true, repeating = true })
end)

-- The game can hang before mapping a window or after losing focus.
o.bind("SUPER + ALT + Escape", "Force quit Steam game (press twice)", "~/.config/scripts/steam-game-stop",
  { submap_universal = true, dont_inhibit = true, allow_input_capture = true })

hl.on("window.active", sync)
hl.on("window.class", sync)
hl.on("window.fullscreen", sync)
hl.on("window.open", sync)
hl.on("window.close", function(window)
  overrides[window.stable_id] = nil
  hl.timer(sync, { timeout = 1, type = "oneshot" })
end)
hl.on("keybinds.submap", function(name)
  if name == "" then
    hl.timer(sync, { timeout = 1, type = "oneshot" })
  end
end)
hl.on("config.reloaded", sync)
hl.on("hyprland.start", sync)

o.window("steam_app_.*", { workspace = "3", idle_inhibit = "focus" })
o.window("gamescope", { workspace = "3", idle_inhibit = "focus" })

-- Let Hyprland cover the screen for borderless Deadlock. Keep frame callbacks
-- going while away and leave direct scanout off on the NVIDIA setup.
o.window("^steam_app_1422450$", { fullscreen_state = "2 0", render_unfocused = true })
hl.config({ render = { direct_scanout = 0 } })
