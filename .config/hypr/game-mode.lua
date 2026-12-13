-- Protect in-game shortcuts in windowed, borderless and fullscreen games.
-- Insert overrides automatic mode for just the focused window.
local navigation = require("hypr.spaces")
local overrides = {}

local function is_game(window)
  local override = overrides[window.stable_id]
  if override ~= nil then
    return override
  end
  local class = window.class or ""
  return o.has_tag(window, "game") or class:match("^steam_app_%d+$") or class:match("^gamescope")
end

-- A floating Steam dialog can cover a game while the game still owns the
-- pointer. Place other apps on Space 1 before Hyprland tries to focus them.
-- Use rule handles so leaving the game restores Omarchy's activation policy.
local desktop_classes = "negative:^(steam_app_[0-9]+|gamescope.*|gameoverlayui)$"
local redirect = hl.window_rule({
  enabled = false,
  match = { workspace = "3", tag = "negative:game", class = desktop_classes },
  workspace = "1 silent",
  pin = false,
})
local block_activation = hl.window_rule({
  enabled = false,
  match = { tag = "negative:game", class = desktop_classes },
  focus_on_activate = false,
})

local function protect_space()
  local space = hl.get_workspace(3)
  local occupied, focused = false, false
  for _, window in ipairs(space and space:get_windows() or {}) do
    if window.mapped and not window.hidden and is_game(window) then
      occupied = true
      focused = focused or window.active
    end
  end
  if redirect:is_enabled() ~= occupied then
    redirect:set_enabled(occupied)
  end
  if block_activation:is_enabled() ~= focused then
    block_activation:set_enabled(focused)
  end
end

local function sync()
  protect_space()
  local submap = hl.get_current_submap()
  if submap ~= "" and submap ~= "game" then
    return -- Omacast owns its submap until it closes.
  end

  local window = hl.get_active_window()
  local enabled = window and is_game(window)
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
hl.on("window.open", function(window)
  sync()
  local space = window.workspace
  if not space or space.id ~= 3 or not is_game(window) then
    return
  end
  -- The placement rule only catches new windows. Also clear ordinary floating
  -- dialogs left on Space 3 before launch, without disturbing the game's own UI.
  for _, other in ipairs(space:get_windows()) do
    if other.mapped and not other.hidden and other.floating and not other.pinned and other.accepts_input
        and other.pid ~= window.pid and other.class ~= "gameoverlayui" and not is_game(other) then
      hl.dispatch(hl.dsp.window.move({ window = other, workspace = "1", follow = false }))
    end
  end
end)
-- A move is reported before the window arrives at its new workspace.
hl.on("window.move_to_workspace", function()
  hl.timer(protect_space, { timeout = 1, type = "oneshot" })
end)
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

-- Keep Deadlock's borderless window rendering while away. Don't fullscreen
-- modal dialogs that share the game's class.
o.window({ class = "^steam_app_1422450$", modal = false }, { fullscreen_state = "2 0", render_unfocused = true })
hl.config({ render = { direct_scanout = 0 } })
