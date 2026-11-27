-- How a bar's fill moves: xivbar's update_bar. Widths are in the addon's UI pixels (whole numbers, 0 to the bar's
-- width); each step closes a tenth of the gap, at least one pixel.
local M = {}

-- xivbar ran one step per rendered frame; steps are counted at this rate here, whatever the frame rate.
M.RATE = 60
-- The most steps taken in one frame, after a long one.
local MAX_STEPS = 10

-- The width a percentage fills.
function M.target(percent, bar_width)
  return math.floor((math.max(0, math.min(100, percent)) / 100) * bar_width)
end

-- One step from `old` towards `new`.
function M.step(old, new, bar_width)
  if old < new then
    return math.min(old + math.ceil((new - old) * 0.1), bar_width)
  elseif old > new then
    return math.max(old - math.ceil((old - new) * 0.1), 0)
  end
  return old
end

-- `steps` steps.
function M.advance(old, new, bar_width, steps)
  for _ = 1, steps do
    if old == new then break end
    old = M.step(old, new, bar_width)
  end
  return old
end

-- A frame clock: tick(dt) returns how many steps the frame is worth.
function M.clock()
  local owed = 0
  return function(dt)
    owed = owed + dt * M.RATE
    local steps = math.floor(owed)
    owed = owed - steps
    return math.min(steps, MAX_STEPS)
  end
end

return M
