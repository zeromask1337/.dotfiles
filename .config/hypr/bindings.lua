-- NuPhy in Mac mode already reports Command as Super and Option as Alt.
-- Leave Ctrl and Caps Lock (tap switches layout, hold is Hyper) alone.
-- Keep mouse move/resize and the Quake console; window focus/move/resize live on Hyper.
for _, key in ipairs({
  "J", "ALT + F", "ALT + G", "ALT + S", "ALT + L", "Home", "ALT + Home",
  "CTRL + TAB", "ALT + TAB", "ALT + SHIFT + TAB", "CTRL + LEFT", "CTRL + RIGHT",
  "mouse_down", "mouse_up", "ALT + mouse_down", "ALT + mouse_up",
}) do
  hl.unbind("SUPER + " .. key)
end
for _, direction in ipairs({ "LEFT", "RIGHT", "UP", "DOWN" }) do
  for _, modifiers in ipairs({ "SUPER + ALT", "SUPER + SHIFT + CTRL", "SUPER + SHIFT + ALT" }) do
    hl.unbind(modifiers .. " + " .. direction)
  end
end
for code = 10, 19 do
  hl.unbind("SUPER + SHIFT + code:" .. code)
  hl.unbind("SUPER + SHIFT + ALT + code:" .. code)
  if code <= 14 then
    hl.unbind("SUPER + ALT + code:" .. code)
  end
end
for _, modifiers in ipairs({ "SUPER + SHIFT", "SUPER + ALT", "SUPER + SHIFT + ALT", "SUPER + CTRL", "SUPER + CTRL + SHIFT" }) do
  hl.unbind(modifiers .. " + code:20")
  hl.unbind(modifiers .. " + code:21")
end
-- Free the Hyper plane (Ctrl+Alt+Super, with or without Shift) for personal bindings.
for _, key in ipairs({ "F", "comma", "Delete", "C", "R", "T", "B", "W", "D", "E", "Z" }) do
  for _, modifiers in ipairs({ "SUPER + CTRL + ALT", "SUPER + SHIFT + CTRL + ALT" }) do
    hl.unbind(modifiers .. " + " .. key)
  end
end

-- AeroSpace window layer on Hyper (hold Caps): focus, swap, tiling, and smart resize.
local hyper_focus = {
  { key = "H", direction = "l", label = "left" },
  { key = "J", direction = "d", label = "down" },
  { key = "K", direction = "u", label = "up" },
  { key = "L", direction = "r", label = "right" },
}
for _, binding in ipairs(hyper_focus) do
  o.bind("SUPER + CTRL + ALT + " .. binding.key, "Focus window " .. binding.label, hl.dsp.focus({ direction = binding.direction }))
  o.bind("SUPER + SHIFT + CTRL + ALT + " .. binding.key, "Swap window " .. binding.label, hl.dsp.window.swap({ direction = binding.direction }))
end
o.bind("SUPER + CTRL + ALT + T", "Next Space mode", "omarchy-hyprland-workspace-layout-toggle")

local function hyper_resize(axis, delta)
  local args = { x = 0, y = 0, relative = true }
  args[axis] = delta
  hl.dispatch(hl.dsp.window.resize(args))
end

local function hyper_dimension(axis)
  local window = hl.get_active_window()
  return window and window.size and window.size[axis]
end

-- AeroSpace's "resize smart": shrink/grow along the tiling axis, regardless
-- of which side of the split the focused window is on.
local function smart_resize(delta)
  for _, axis in ipairs({ "x", "y" }) do
    local before = hyper_dimension(axis)
    if before then
      hyper_resize(axis, delta)
      local after = hyper_dimension(axis)
      local changed = after and after - before or 0
      if changed ~= 0 then
        if (changed > 0) ~= (delta > 0) then
          hyper_resize(axis, -2 * delta)
        end
        return
      end
    end
  end
end

o.bind("SUPER + SHIFT + CTRL + ALT + code:20", "Shrink window (smart)", function() smart_resize(-50) end)
o.bind("SUPER + SHIFT + CTRL + ALT + code:21", "Grow window (smart)", function() smart_resize(50) end)

-- Keep the capture shortcuts, including the clipboard-only region on Cmd+Shift+E.
o.bind("SUPER + SHIFT + 3", "Screenshot (full screen)", "omarchy capture screenshot fullscreen")
o.bind("SUPER + SHIFT + 4", "Screenshot (region)", "omarchy capture screenshot region")
o.rebind("SUPER + SHIFT + E", "Screenshot (region, clipboard only)", "omarchy capture screenshot region copy")
o.bind("SUPER + SHIFT + 5", "Screen recording", "omarchy capture screenrecording --stop-recording || omarchy capture screenrecording")

-- Physical XKB codes keep synthetic letters working under both US and Russian.
-- As in Omarchy's clipboard helper, release explicitly so a tab/focus change
-- during the shortcut cannot turn one press into a repeating command.
local function tap(mods, key)
  hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
  hl.timer(function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
  end, { timeout = 40, type = "oneshot" })
end

local function terminal()
  local window = hl.get_active_window()
  return window and o.has_tag(window, "terminal")
end

-- Only forward shortcuts with a known terminal equivalent. Blind Ctrl+Z
-- suspends jobs, Ctrl+S stops output, and Ctrl+W erases the previous word.
local function command(key, label, code, terminal_mods, terminal_code)
  o.rebind("SUPER + " .. key, label, function()
    if terminal() then
      if terminal_mods then
        tap(terminal_mods, "code:" .. (terminal_code or code))
      end
    else
      tap("CTRL", "code:" .. code)
    end
  end)
end

command("A", "Select all", 38, "CTRL SHIFT")
command("C", "Universal copy", 54, "CTRL SHIFT")
command("V", "Universal paste", 55, "CTRL SHIFT")
command("X", "Universal cut", 53)
command("Z", "Undo", 52, "CTRL SHIFT", 20) -- Ctrl+_ in the shell
command("T", "New tab", 28, "CTRL SHIFT")
command("W", "Close tab", 25, "CTRL SHIFT")
command("F", "Find", 41, "CTRL SHIFT")
command("N", "New window", 57, "CTRL SHIFT")
command("L", "Address bar or clear terminal", 46, "CTRL")
command("S", "Save", 39)
command("O", "Open", 32)
command("P", "Print", 33)
command("R", "Reload", 27)
command("D", "Bookmark", 40)
command("G", "Find next", 42)
command("B", "Bold", 56)
command("U", "Underline", 30)
command("I", "Italic", 31)
command("comma", "Preferences", 59)
command("code:20", "Zoom out", 20, "CTRL")
command("code:21", "Zoom in", 21, "CTRL")

-- Forward shifted shortcuts to applications. Keep the Activity launcher on
-- Cmd+Option+T, since Cmd+Shift+T reopens a closed tab.
o.bind("SUPER + ALT + T", "Activity", { tui = "btop" })
o.bind("SUPER + ALT + N", "Editor", { omarchy = "editor" })
for _, spec in ipairs({
  { "Z", "Redo", 52 }, { "V", "Paste plain text", 55 },
  { "T", "Reopen closed tab", 28 }, { "S", "Save as", 39 },
  { "P", "Command palette", 33 }, { "R", "Reload without cache", 27 },
  { "N", "New private window or folder", 57 }, { "W", "Close window", 25 },
}) do
  o.rebind("SUPER + SHIFT + " .. spec[1], spec[2], function()
    if not terminal() or spec[1] == "V" or spec[1] == "N" then
      tap("CTRL SHIFT", "code:" .. spec[3])
    end
  end)
end

-- Firefox/Zen and Ghostty use Alt+number for tabs. Chromium uses Ctrl+number.
-- Forward directly to the app so the Alt shortcut doesn't change Spaces.
for slot = 1, 10 do
  local code = "code:" .. (9 + slot)
  local label = slot == 10 and "Reset zoom" or "Select tab " .. slot
  o.rebind("SUPER + " .. code, label, function()
    local window = hl.get_active_window()
    local alt = slot < 10 and window and (o.has_tag(window, "terminal") or o.has_tag(window, "firefox-based-browser"))
    tap(alt and "ALT" or "CTRL", code)
  end)
  o.bind("ALT + SHIFT + " .. code, "Move window to workspace " .. slot, o.workspaces.move_window(slot))
end

local function shortcut(keys, label, mods, key)
  o.rebind(keys, label, hl.dsp.send_shortcut({ mods = mods, key = key }))
end

shortcut("SUPER + SHIFT + bracketleft", "Previous tab", "CTRL", "Page_Up")
shortcut("SUPER + SHIFT + bracketright", "Next tab", "CTRL", "Page_Down")
shortcut("SUPER + bracketleft", "Go back", "ALT", "Left")
shortcut("SUPER + bracketright", "Go forward", "ALT", "Right")
shortcut("SUPER + LEFT", "Line start", "", "Home")
shortcut("SUPER + RIGHT", "Line end", "", "End")
shortcut("SUPER + UP", "Document start", "CTRL", "Home")
shortcut("SUPER + DOWN", "Document end", "CTRL", "End")
shortcut("SUPER + SHIFT + LEFT", "Mark to line start", "SHIFT", "Home")
shortcut("SUPER + SHIFT + RIGHT", "Mark to line end", "SHIFT", "End")
shortcut("SUPER + SHIFT + UP", "Mark to document start", "CTRL SHIFT", "Home")
shortcut("SUPER + SHIFT + DOWN", "Mark to document end", "CTRL SHIFT", "End")
shortcut("ALT + LEFT", "Word left", "CTRL", "Left")
shortcut("ALT + RIGHT", "Word right", "CTRL", "Right")
shortcut("ALT + SHIFT + LEFT", "Mark word left", "CTRL SHIFT", "Left")
shortcut("ALT + SHIFT + RIGHT", "Mark word right", "CTRL SHIFT", "Right")
shortcut("ALT + BACKSPACE", "Delete word left", "CTRL", "BackSpace")
shortcut("ALT + Delete", "Delete word right", "CTRL", "Delete")

local function delete_to(edge, key, shell_code)
  return function()
    if terminal() then
      tap("CTRL", shell_code)
    else
      tap("SHIFT", edge)
      tap("", key)
    end
  end
end
o.rebind("SUPER + BACKSPACE", "Delete to line start", delete_to("Home", "BackSpace", "code:30"))
o.bind("SUPER + Delete", "Delete to line end", delete_to("End", "Delete", "code:45"))

-- Keep Option available on both sides. F9 still provides push-to-talk.
if o.dictation_installed and o.dictation_installed() then
  hl.unbind("ALT + Alt_R")
  o.bind("SUPER + CTRL + SHIFT + X", "Agents", { panel = "omarchy.agents" })
  o.rebind("SUPER + CTRL + X", "Toggle dictation", "omarchy-dictation toggle")
  o.bind_hold("F9", "Start dictation (push-to-talk)", "omarchy-dictation start", "Stop dictation (push-to-talk)", "omarchy-dictation stop")
end

-- Hyprland rejects unmodified text keys for xx-hotkey global shortcuts, so
-- PTT/mute is handled here instead: mute the default source while T is held,
-- only when a Steam game has focus (Proton steam_app_<id> or native Steam).
local steam_mute_held = false

local function steam_game_focused()
  local window = hl.get_active_window()
  if not window then
    return false
  end
  return o.has_tag(window, "steam-game") or (window.class or ""):match("^steam_app_%d+$") ~= nil
end

local function steam_push_to_mute()
  if steam_mute_held or not steam_game_focused() then
    return
  end
  steam_mute_held = true
  hl.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 1")
end

local function steam_push_to_mute_release()
  if not steam_mute_held then
    return
  end
  steam_mute_held = false
  hl.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 0")
end

o.bind_hold(
  "code:28",
  "Push-to-mute in Steam games (mute)",
  steam_push_to_mute,
  "Push-to-mute in Steam games (unmute)",
  steam_push_to_mute_release,
  { non_consuming = true }
)

-- Replace the stock workspace/window cycling bindings with Mac navigation.
hl.unbind("SUPER + TAB")
hl.unbind("SUPER + SHIFT + TAB")
hl.unbind("ALT + TAB")
hl.unbind("ALT + SHIFT + TAB")
hl.unbind("SUPER + CTRL + F")
local navigation = require("hypr.spaces")
navigation("ALT")
require("hypr.game-mode")

-- flea --default: begin. Written by `flea --default`; `flea --default off` removes the block whole.
do
  local rebind = o.rebind or function(keys, ...) hl.unbind(keys) o.bind(keys, ...) end
  rebind("SUPER + SHIFT + F", "File manager", { launch = 'flea --gui' })
  rebind("SUPER + ALT + SHIFT + F", "File manager (cwd)", { launch = 'flea --gui "$(omarchy-cmd-terminal-cwd)"' })
end
-- flea --default: end.

-- flea --picker: begin. Written by `flea --picker`; `flea --picker off` removes the block whole.
o.window("com.thisisgm.flea.picker", { tag = "+floating-window" })
-- flea --picker: end.
