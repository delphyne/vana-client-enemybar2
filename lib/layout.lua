-- Where a bar's pieces go: the addon's bars.move, and its default places. The addon worked in Windower's UI pixels;
-- here every length is multiplied by `k`, the window pixels per UI unit. Places are window pixels.
local M = {}

M.HEIGHT = 12
-- The addon's default places, for a 1920 x 1080 UI.
local DEFAULTS = {
  target = { x = 650, y = 750 },
  subtarget = { x = 680, y = 700 },
  focustarget = { x = 680, y = 670 },
  aggro = { x = 350, y = 550 },
}

-- A HUD place below zero counts from the far edge, so nothing goes there.
local function px(v)
  return math.max(0, math.floor(v))
end

-- A bar's pieces for its top left corner (x, y), its width and its font size. Each has x and y; images and the grip
-- have w and h. `action` and `dist` are texts whose right edge is at x.
function M.parts(x, y, width, font_size, k)
  local inset = math.floor(width / 100)
  local h = M.HEIGHT * k
  local function at(dx, dy, w, ph)
    return { x = px(x + dx * k), y = px(y + dy * k), w = w and w * k, h = ph and ph * k }
  end
  return {
    indicator = at(-16, 0, 12, 12),
    cap_l = at(0, 0, 1, 12),
    bg = at(1, 0, width, 12),
    fg = at(1, 0, width, 12),
    cap_r = at(1 + width, 0, 1, 12),
    name = at(inset, 3 + (14 - font_size) / 4),
    action = at(width - inset, 2 - font_size),
    arrow = at(width + 8, 0, 12, 12),
    tname = at(width + 24, 2 - math.floor(font_size / 2)),
    dist = at(-20, 4 - math.floor(font_size / 2)),
    status = at(width + 4, 0, 18, 12),
    -- What a drag takes hold of in setup mode: the bar and the name over it.
    grip = { x = px(x), y = px(y - 2 * k), w = (width + 2) * k, h = h + (2 + font_size) * k },
  }
end

-- Keeps a bar of this width on the screen.
function M.clamp(x, y, width, k, screen_w, screen_h)
  local max_x = math.max(0, screen_w - (width + 2) * k)
  local max_y = math.max(0, screen_h - M.HEIGHT * k)
  return math.max(0, math.min(math.floor(x), math.floor(max_x))), math.max(0, math.min(math.floor(y), math.floor(max_y)))
end

-- Where a bar starts until it is dragged or placed.
function M.default(bar, width, k, screen_w, screen_h)
  local d = DEFAULTS[bar]
  return M.clamp(d.x * k, d.y * k, width, k, screen_w, screen_h)
end

-- The top of the i-th aggro bar (from 1) of a stack starting at y.
function M.stack(y, i, dir, padding, k)
  local step = padding * k * (i - 1)
  if dir == "up" then return y - step end
  return y + step
end

-- A drag's place snapped to a grid of 10 pixels.
function M.snap(x, y)
  return math.floor(x / 10) * 10, math.floor(y / 10) * 10
end

return M
