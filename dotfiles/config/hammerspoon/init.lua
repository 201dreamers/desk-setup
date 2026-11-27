-- Two independent Hammerspoon modules, both driven by skhd keybinds:
--
-- windowSwitcher - visual keyboard window switcher, scoped to the current Space.
-- Trigger: skhd sends `alt-tab` / `cmd-tab` -> `hs -c 'windowSwitcher.show()'`
-- (see skhdrc). Once the overlay is open (release the modifier key):
--   tab / down / j        -> next window
--   shift-tab / up / k    -> previous window
--   1-9, 0                -> focus window with that number (0 = 10th)
--   a then 1-9, 0         -> focus windows 11-20
--   click a badge         -> focus that window (click outside = cancel)
--   return / cmd          -> focus selected window (unminimizing if needed)
--   escape                -> cancel
-- Implementation is split across window_switcher/:
--   sources.lua    - which windows are candidates (current-Space query)
--   cache.lua      - keeps those lists prebuilt so opening draws instantly
--   overlay.lua    - how the switcher looks (canvas drawing)
--   controller.lua - state + keybindings + the show/hide/toggle API below
--
-- windowMover - moves the focused window to another Space. Trigger: skhd
-- sends `ctrl+cmd-1..9` -> `hs -c 'windowMover.moveToSpace(N)'` (see window_mover/).
--
-- spaceSwitcher - jumps to the last Space on the current screen, fullscreen
-- ones included. Trigger: skhd sends `ctrl+cmd-l` ->
-- `hs -c 'spaceSwitcher.focusLast()'` (see space_switcher/).
--
-- scrollGestures - mouse-wheel stand-ins for three-finger trackpad swipes
-- (see scroll_gestures/). No skhd involved, it taps scroll events itself:
--   cmd + ctrl + scroll up/down          -> Mission Control / App Expose
--   cmd + shift + scroll up/down         -> previous / next Space

-- Required so `hs -c '...'` (what skhd calls above) has a message port to
-- connect to. Also install the CLI once, from the Hammerspoon Console:
--   hs.ipc.cliInstall()
require("hs.ipc")

-- macOS waits up to 6s for an app to answer an accessibility query. One
-- hung app would freeze every window lookup (switcher, mover) that long;
-- 1s is still generous for any healthy app.
hs.window.timeout(1)

-- Reload this config automatically on save, instead of needing a manual
-- Hammerspoon reload every time a file under here changes.
hs.pathwatcher.new(os.getenv("HOME") .. "/.hammerspoon/", hs.reload):start()

local windowSwitcher = require("window_switcher.controller")
local windowMover = require("window_mover")
local spaceSwitcher = require("space_switcher")
local scrollGestures = require("scroll_gestures")
scrollGestures.start()

-- Exposed as globals so `hs -c '...'` (invoked from skhd) can reach them.
_G.windowSwitcher = windowSwitcher
_G.windowMover = windowMover
_G.spaceSwitcher = spaceSwitcher

return windowSwitcher
