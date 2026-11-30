-- Where a bar's pieces go, and its default places. The frame and the fill are xivbar's: a frame 12 high with its
-- "HP" label under the left end, and a fill 8 high inside it, 2 down and 4 in. The places round the bar (the action,
-- the distance, who it is after) are enemybar2's. The addons worked in Windower's UI pixels; here every length is
-- multiplied by `k`, the window pixels per UI unit. Places are window pixels; a place is kept as an anchor (below).
local M = {}

-- The frame image's height: the frame (12) and the label under it.
M.HEIGHT = 24
local FILL = { x = 4, y = 2, h = 8 }
-- How far the frame's right end starts before the fill's.
local TAIL = 6
-- How much wider a frame is than its fill: 4 before it and 5 after. A bar's Width setting is its frame's, so a bar
-- 460 wide spans xivbar's three (its frames run from 11 to 470 of its 472).
M.EXTRA = 9
-- The furthest a theme's art reaches left of a bar's place (ffxiv-legacy's wing): bars keep this far from the edges.
M.WING = 11

-- Each theme's pieces, as tools/themes.py cut them from xivbar's background:
--   left: from the left end's edge to where the fill starts; cap_l, cap_r: the ends' widths;
--   label: the width of the "HP" under the bar, from where the fill starts; stroke: the outline of its texts.
M.THEMES = {
  ffxiv = { left = 4, cap_l = 29, cap_r = 11, label = 24, stroke = { 80, 70, 30, 150 } },
  ffxi = { left = 4, cap_l = 29, cap_r = 11, label = 15 },
  ["ffxiv-legacy"] = { left = 15, cap_l = 48, cap_r = 12, label = 20 },
}
M.DEFAULT_THEME = "ffxiv"
local STROKE = { 50, 50, 50, 200 }

-- A theme's geometry and files; a name that is not a theme gives the default one.
function M.theme(name)
  if not M.THEMES[name] then name = M.DEFAULT_THEME end
  local g = M.THEMES[name]
  local dir = "img/themes/" .. name .. "/"
  return { name = name, left = g.left, cap_l = g.cap_l, cap_r = g.cap_r, label = g.label, stroke = g.stroke or STROKE,
    images = { cap_l = dir .. "cap_l.png", bg = dir .. "body.png", cap_r = dir .. "cap_r.png", fg = dir .. "fill.png" } }
end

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

-- From a bar's place to the right edge of its frame.
local function reach(width, theme)
  return FILL.x + width - TAIL + theme.cap_r
end

-- A bar's pieces for its place (x, y: the top left corner of an ffxiv frame), its width (the fill's, when full:
-- the Width setting less M.EXTRA), its
-- font size and its theme (M.theme's result). Each has x and y; images and the grip have w and h. `action`, `hp` and
-- `dist` are texts whose right edge is at x.
function M.parts(x, y, width, font_size, k, theme)
  local inset = math.max(2, math.floor(width / 100))
  local right = reach(width, theme)
  local wing = theme.left - FILL.x
  local text_y = FILL.y + (14 - font_size) / 4
  local function at(dx, dy, w, h)
    return { x = px(x + dx * k), y = px(y + dy * k), w = w and w * k, h = h and h * k }
  end
  local parts = {
    indicator = at(-16 - wing, 0, 12, 12),
    cap_l = at(-wing, 0, theme.cap_l, M.HEIGHT),
    cap_r = at(right - theme.cap_r, 0, theme.cap_r, M.HEIGHT),
    fg = at(FILL.x, FILL.y, width, FILL.h),
    -- As xivbar's numbers: level with the fill's top and hanging below the bar, the name after the label.
    name = at(FILL.x + theme.label, text_y),
    hp = at(FILL.x + width - inset, text_y),
    action = at(FILL.x + width - inset, 2 - font_size),
    arrow = at(right + 6, 0, 12, 12),
    tname = at(right + 22, 2 - math.floor(font_size / 2)),
    dist = at(-20 - wing, 4 - math.floor(font_size / 2)),
    status = at(right + 2, 0, 18, 12),
    -- What a drag takes hold of in setup mode: the frame, its label and the texts beside it.
    grip = { x = px(x), y = px(y - 2 * k), w = right * k, h = (M.HEIGHT + 2) * k },
  }
  -- The middle is stretched from the end of one cap to the start of the other, so no seam shows at any scale.
  local l, r = parts.cap_l, parts.cap_r
  parts.bg = { x = l.x + l.w, y = l.y, w = math.max(0, r.x - (l.x + l.w)), h = l.h }
  return parts
end

-- Keeps a bar of this width on the screen.
function M.clamp(x, y, width, k, screen_w, screen_h)
  local min_x = math.floor(M.WING * k)
  local max_x = math.max(min_x, math.floor(screen_w - (width + M.EXTRA + M.WING) * k))
  local max_y = math.max(0, math.floor(screen_h - M.HEIGHT * k))
  return math.max(min_x, math.min(math.floor(x), max_x)), math.max(0, math.min(math.floor(y), max_y))
end

-- A place as it is kept: how far the bar's left end is from the middle of the screen and its top from the bottom,
-- in UI units (hundredths), as xivbar's offsets are. So a bar holds its place beside xivbar on any screen and at any
-- size, and bars with their left ends in line stay in line.
function M.anchor(x, y, k, screen_w, screen_h)
  local function units(v) return math.floor(v / k * 100 + 0.5) / 100 end
  return { dx = units(x - screen_w / 2), dy = units(y - screen_h) }
end

-- The window pixels of a kept place on this screen.
function M.anchored(a, k, screen_w, screen_h)
  return math.floor(screen_w / 2 + a.dx * k + 0.5), math.floor(screen_h + a.dy * k + 0.5)
end

-- Where a bar starts until it is dragged or placed. The target bar starts in the middle of the screen, as xivbar
-- is, so the two line up.
function M.default(bar, width, k, screen_w, screen_h)
  local d = DEFAULTS[bar]
  local x = bar == "target" and (screen_w - (width + M.EXTRA) * k) / 2 or d.x * k
  return M.clamp(x, d.y * k, width, k, screen_w, screen_h)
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
