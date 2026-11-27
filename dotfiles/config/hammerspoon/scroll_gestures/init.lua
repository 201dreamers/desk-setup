-- Mouse-wheel stand-ins for three-finger trackpad swipes:
--   cmd + ctrl + scroll up            -> Mission Control   (swipe up)
--   cmd + ctrl + scroll down          -> App Expose        (swipe down)
--   cmd + shift + scroll up           -> previous Space    (swipe right)
--   cmd + shift + scroll down         -> next Space        (swipe left)
--
-- "Up" means the wheel rolled away from you, whatever the Natural scrolling
-- setting: macOS flips scroll deltas for natural scrolling, and this undoes
-- that so the wheel's physical direction matches the finger direction.
--
-- One spin of the wheel sends a burst of scroll events. Their movement adds
-- up until it passes TRIGGER_POINTS, which fires the action once; the rest
-- of the burst is swallowed until the wheel has been still for
-- QUIET_SECONDS, so one spin = one swipe. Adding up first, instead of
-- trusting the first event, matters because a burst can open with a 1-point
-- tick in the wrong direction.
--
-- Quick repeated flicks can come closer together than QUIET_SECONDS. Each
-- flick from this mouse opens with a 1-point tick after a pause (events
-- inside a flick are under 50ms apart, flicks 150ms+), so such a tick after
-- FLICK_PAUSE_SECONDS also starts a new burst - one flick = one swipe, with
-- the modifiers held throughout.
--
-- Spaces switch through macOS's own Control+Left/Right shortcuts ("Move
-- left/right a space" in Keyboard Shortcuts > Mission Control - must stay
-- enabled). Mission Control / App Expose go through hs.spaces, which posts
-- the same notification the trackpad gesture does.

local M = {}

local QUIET_SECONDS = 0.35
local TRIGGER_POINTS = 10
local FLICK_PAUSE_SECONDS = 0.1

local props = hs.eventtap.event.properties

-- Read once at load: changing the Natural scrolling setting needs a
-- Hammerspoon reload to be picked up.
local function naturalScrolling()
    local output = hs.execute("defaults read -g com.apple.swipescrolldirection")
    return output and output:match("^%s*1") ~= nil
end

local directionSign = naturalScrolling() and -1 or 1

local actions = {
    vertical = {
        up = hs.spaces.toggleMissionControl,
        down = hs.spaces.toggleAppExpose,
    },
    horizontal = {
        -- fn is part of the shortcut as macOS registers it (arrow keys carry
        -- the fn flag); a synthesized ctrl+arrow without it is ignored.
        up = function() hs.eventtap.keyStroke({ "ctrl", "fn" }, "left", 0) end,
        down = function() hs.eventtap.keyStroke({ "ctrl", "fn" }, "right", 0) end,
    },
}

-- Current burst: when its last event arrived (nil when idle), how far the
-- wheel has moved so far, and whether it already fired its action.
local lastEventAt = nil
local accumulated = 0
local fired = false

local function actionGroup(flags)
    if flags:containExactly({ "cmd", "ctrl" }) then
        return actions.vertical
    end
    if flags:containExactly({ "cmd", "shift" }) then
        return actions.horizontal
    end
    return nil
end

-- Wheel movement in points, normalized so positive means rolled away from
-- you.
local function wheelDelta(event)
    return event:getProperty(props.scrollWheelEventPointDeltaAxis1) * directionSign
end

local tap = hs.eventtap.new({ hs.eventtap.event.types.scrollWheel }, function(event)
    local group = actionGroup(event:getFlags())
    if not group then
        return false
    end

    local now = hs.timer.secondsSinceEpoch()
    local delta = wheelDelta(event)
    local pause = lastEventAt and (now - lastEventAt) or math.huge
    local flickStart = pause >= FLICK_PAUSE_SECONDS and math.abs(delta) <= 1
    if pause >= QUIET_SECONDS or flickStart then
        accumulated = 0
        fired = false
    end
    lastEventAt = now
    if fired then
        return true
    end

    accumulated = accumulated + delta
    if math.abs(accumulated) >= TRIGGER_POINTS then
        fired = true
        -- Run outside the tap callback so a slow action can't stall the tap
        -- (macOS disables taps whose callbacks take too long).
        hs.timer.doAfter(0, accumulated > 0 and group.up or group.down)
    end
    return true
end)

function M.start()
    tap:start()
end

function M.stop()
    tap:stop()
end

return M
