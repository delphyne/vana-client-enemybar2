-- lib/look.lua, lib/layout.lua, lib/ease.lua and lib/args.lua.
local T = require("test.t")
local Tracking = require("lib.tracking")
local look = require("lib.look")
local layout = require("lib.layout")
local ease = require("lib.ease")
local args = require("lib.args")
local W = require("test.world")

local function setup()
  local w = W.new()
  return Tracking.new(w.world), w
end

return {
  ["a name's colour says whose it is"] = function()
    local t, w = setup()
    local e, c = w.entities, look.COLOURS
    local function tint(id) return look.tint(t, e[id], W.ME) end
    T.equal(tint(W.MOB), c.unclaimed)
    e[W.MOB].claim = W.ME
    T.equal(tint(W.MOB), c.ours)
    e[W.MOB].claim = W.FRIEND
    T.equal(tint(W.MOB), c.ours)
    e[W.MOB].claim = W.PET
    T.equal(tint(W.MOB), c.ours)
    e[W.MOB].claim = W.ALLY
    T.equal(tint(W.MOB), c.alliance)
    e[W.MOB].claim = W.STRANGER
    T.equal(tint(W.MOB), c.other)
    e[W.MOB].hpp = 0
    T.equal(tint(W.MOB), c.dead)
    T.equal({ tint(W.ME), tint(W.STRANGER) }, { c.player, c.player })
    T.equal({ tint(W.FRIEND), tint(W.ALLY), tint(W.PET) }, { c.ally, c.ally, c.ally })
    T.equal(tint(W.NPC), c.npc)
  end,

  ["the icon is for what holds the monster, sleep first"] = function()
    T.equal(look.status(nil), nil)
    T.equal(look.status({}), nil)
    T.equal(look.status({ [134] = {} }), nil)
    T.equal({ look.status({ [2] = {} }), look.status({ [19] = {} }), look.status({ [193] = {} }) },
      { "sleep", "sleep", "sleep" })
    T.equal({ look.status({ [7] = {} }), look.status({ [28] = {} }), look.status({ [11] = {} }) },
      { "petrified", "terror", "bound" })
    T.equal(look.status({ [11] = {}, [2] = {} }), "sleep")
    T.equal(look.status_path("bound"), "img/icons/bound.png")
  end,

  ["setup mode has a made-up view for every bar"] = function()
    for _, bar in ipairs(args.BARS) do
      local v = look.demo(bar)
      assert(v.name and v.hpp and v.dist and v.action and v.enmity.name and v.tint, bar)
    end
    T.equal({ look.demo("target").hpp, look.demo("subtarget").target_type }, { 79, 2 })
  end,

  ["a bar's pieces: xivbar's frame and fill, with enemybar2's texts round them"] = function()
    local p = layout.parts(650, 750, 600, 14, 1, layout.theme("ffxiv"))
    T.equal(p.cap_l, { x = 650, y = 750, w = 29, h = 24 })
    T.equal(p.bg, { x = 679, y = 750, w = 569, h = 24 })
    T.equal(p.cap_r, { x = 1248, y = 750, w = 11, h = 24 })
    -- The fill sits 4 in and 2 down, 8 high, as in xivbar.
    T.equal(p.fg, { x = 654, y = 752, w = 600, h = 8 })
    T.equal(p.indicator, { x = 634, y = 750, w = 12, h = 12 })
    T.equal(p.name, { x = 678, y = 752 })
    T.equal(p.hp, { x = 1248, y = 752 })
    T.equal(p.action, { x = 1248, y = 738 })
    T.equal(p.arrow, { x = 1265, y = 750, w = 12, h = 12 })
    T.equal(p.tname, { x = 1281, y = 745 })
    T.equal(p.dist, { x = 630, y = 747 })
    T.equal(p.status, { x = 1261, y = 750, w = 18, h = 12 })
    T.equal(p.grip, { x = 650, y = 748, w = 609, h = 26 })
  end,

  ["a theme has its files, its outline and its own ends"] = function()
    local t = layout.theme("ffxi")
    T.equal(t.images, { cap_l = "img/themes/ffxi/cap_l.png", bg = "img/themes/ffxi/body.png",
      cap_r = "img/themes/ffxi/cap_r.png", fg = "img/themes/ffxi/fill.png" })
    T.equal({ t.stroke, layout.theme("ffxiv").stroke }, { { 50, 50, 50, 200 }, { 80, 70, 30, 150 } })
    T.equal(layout.theme("nonesuch").name, "ffxiv")
    -- ffxiv-legacy's wing reaches left of the bar's place, and its right end is wider; the fill stays put.
    local p = layout.parts(650, 750, 600, 14, 1, layout.theme("ffxiv-legacy"))
    T.equal(p.cap_l, { x = 639, y = 750, w = 48, h = 24 })
    T.equal(p.bg, { x = 687, y = 750, w = 561, h = 24 })
    T.equal(p.cap_r, { x = 1248, y = 750, w = 12, h = 24 })
    T.equal(p.fg, { x = 654, y = 752, w = 600, h = 8 })
    T.equal({ p.indicator.x, p.dist.x, p.arrow.x, p.name.x }, { 623, 619, 1266, 674 })
  end,

  ["the scale sizes a bar from its corner, the middle meets both ends, and nothing goes below zero"] = function()
    local p = layout.parts(100, 100, 200, 12, 2, layout.theme("ffxiv"))
    T.equal(p.cap_l, { x = 100, y = 100, w = 58, h = 48 })
    T.equal(p.bg, { x = 158, y = 100, w = 338, h = 48 })
    T.equal(p.cap_r, { x = 496, y = 100, w = 22, h = 48 })
    T.equal(p.fg, { x = 108, y = 104, w = 400, h = 16 })
    p = layout.parts(101, 100, 200, 12, 1.5, layout.theme("ffxiv"))
    assert(p.bg.x == p.cap_l.x + p.cap_l.w and p.bg.x + p.bg.w == p.cap_r.x, "a seam at a scale of 1.5")
    p = layout.parts(0, 0, 200, 12, 1, layout.theme("ffxiv"))
    T.equal({ p.indicator.x, p.dist.x, p.action.y }, { 0, 0, 0 })
  end,

  ["the default places are the addon's, scaled and kept on the screen"] = function()
    -- The target bar starts in the middle, as xivbar is: a frame 460 wide lies on xivbar's (730 to 1190).
    T.equal({ layout.default("target", 451, 1, 1920, 1080) }, { 730, 750 })
    T.equal({ layout.default("target", 600, 1, 1920, 1080) }, { 655, 750 })
    T.equal({ layout.default("subtarget", 300, 1, 1920, 1080) }, { 680, 700 })
    T.equal({ layout.default("aggro", 180, 2, 3840, 2160) }, { 700, 1100 })
    T.equal({ layout.default("target", 600, 1, 1000, 600) }, { 195, 576 })
    -- A bar keeps clear of the edges by the widest theme's wing.
    T.equal({ layout.clamp(-5, -5, 100, 1, 800, 600) }, { 11, 0 })
    -- A place is kept from the bottom middle in UI units, and comes back to the same pixel.
    T.equal(layout.anchor(1535, 1930, 2.03, 3456, 2234), { dx = -95.07, dy = -149.75 })
    T.equal({ layout.anchored({ dx = -95.07, dy = -149.75 }, 2.03, 3456, 2234) }, { 1535, 1930 })
    T.equal({ layout.anchored({ dx = -100, dy = -150 }, 3, 6144, 3456) }, { 2772, 3006 })
    T.equal({ layout.clamp(5000, 5000, 100, 2, 800, 600) }, { 560, 552 })
  end,

  ["a fill is a percentage of the bar, rounded down and kept inside it"] = function()
    T.equal({ ease.target(100, 600), ease.target(50, 600), ease.target(1, 180), ease.target(0, 600) }, { 600, 300, 1, 0 })
    T.equal({ ease.target(150, 600), ease.target(-5, 600) }, { 600, 0 })
  end,

  ["a step closes a tenth of the gap, at least a pixel, and always arrives"] = function()
    T.equal({ ease.step(0, 100, 132), ease.step(100, 0, 132), ease.step(99, 100, 132), ease.step(1, 0, 132),
      ease.step(50, 50, 132) }, { 10, 90, 100, 0, 50 })
    local w = 0
    for _ = 1, 200 do w = ease.advance(w, 132, 132, 1) end
    T.equal({ w, ease.advance(132, 0, 132, 1000), ease.advance(10, 20, 132, 0) }, { 132, 0, 10 })
  end,

  ["the clock turns frame time into steps at 60 a second"] = function()
    local tick = ease.clock()
    T.equal({ tick(1 / 60), tick(1 / 120), tick(1 / 120) }, { 1, 0, 1 })
    T.equal(tick(5), 10)  -- a long frame is capped
  end,

  ["aggro bars stack down or up"] = function()
    T.equal({ layout.stack(550, 1, "down", 27, 1), layout.stack(550, 3, "down", 27, 1) }, { 550, 604 })
    T.equal({ layout.stack(550, 3, "up", 27, 1), layout.stack(550, 2, "down", 27, 2) }, { 496, 604 })
  end,

  ["a snapped drag lands on a grid of ten"] = function()
    T.equal({ layout.snap(127, 349) }, { 120, 340 })
  end,

  ["bars answer to their short names"] = function()
    T.equal({ args.bar("t"), args.bar("ST"), args.bar("a"), args.bar("f"), args.bar("ft"), args.bar("All") },
      { "target", "subtarget", "aggro", "focustarget", "focustarget", "all" })
    T.equal(args.bar("bar"), nil)
    T.equal(args.bars("all"), args.BARS)
    T.equal(args.bars("aggro"), { "aggro" })
  end,

  ["yes and no come in the addon's many words"] = function()
    T.equal({ args.boolean("T"), args.boolean("yes"), args.boolean("on") }, { true, true, true })
    T.equal({ args.boolean("f"), args.boolean("No"), args.boolean("off") }, { false, false, false })
    T.equal(args.boolean("maybe"), nil)
  end,

  ["set reads each setting's kind of value"] = function()
    T.equal(args.set({ "pos", "t", "100", "200" }), { setting = "pos", bar = "target", value = { x = 100, y = 200 } })
    T.equal(args.set({ "color", "all", "1", "2", "3" }), { setting = "colour", bar = "all", value = { 1, 2, 3 } })
    T.equal(args.set({ "WIDTH", "st", "320" }), { setting = "width", bar = "subtarget", value = 320 })
    T.equal(args.set({ "show_dist", "a", "on" }), { setting = "show_dist", bar = "aggro", value = true })
    T.equal(args.set({ "stack_dir", "a", "UP" }), { setting = "stack_dir", bar = "aggro", value = "Up" })
    T.equal(args.set({ "font", "t", "bold" }), { setting = "font", bar = "target", value = "Bold" })
  end,

  ["set says what is wrong in the addon's words"] = function()
    T.equal(args.set({ "width", "nobody", "3" }).error, 'Unknown bar name: "nobody"')
    T.equal(args.set({ "height", "t", "3" }).error, 'Unknown setting: "height"')
    T.equal(args.set({ "pos", "t", "3" }).error, 'not enough arguments for "pos"')
    T.equal(args.set({ "pos", "t", "x", "3" }).error, 'value is not numeric for "pos"')
    T.equal(args.set({ "color", "t", "1", "2" }).error, 'not enough arguments for "color"')
    T.equal(args.set({ "width", "t", "wide" }).error, 'value is not numeric for "width"')
    T.equal(args.set({ "show", "t", "maybe" }).error, 'unknown value for "show"')
    T.equal(args.set({ "stack_dir", "a", "left" }).error, 'unknown value for "stack_dir"')
    T.equal(args.set({ "width" }).error, 'not enough arguments for "set"')
  end,

  ["a setting becomes the /lua set lines that change it"] = function()
    local function lines(...) return args.lua_set("enemybar2", args.set({ ... })) end
    T.equal(lines("width", "t", "500"), { "/lua set enemybar2 target_width 500" })
    T.equal(lines("show", "ft", "off"), { "/lua set enemybar2 focustarget_show false" })
    T.equal(lines("color", "st", "1", "2", "3"), { "/lua set enemybar2 subtarget_colour [1, 2, 3, 255]" })
    T.equal(lines("show_dist", "all", "y"), {
      "/lua set enemybar2 target_show_dist true", "/lua set enemybar2 subtarget_show_dist true",
      "/lua set enemybar2 focustarget_show_dist true", "/lua set enemybar2 aggro_show_dist true" })
    T.equal(lines("count", "all", "8"), { "/lua set enemybar2 aggro_count 8" })
    T.equal(lines("font", "t", "game"), { "/lua set enemybar2 font Game" })
  end,

  ["a name finds the exact entity, else a start, else a part"] = function()
    local list = { { name = "Mandragora Lord" }, { name = "Lordly Rabbit" }, { name = "Lord" }, { name = "Tiny Mandragora" } }
    T.equal(args.find_by_name(list, "lord").name, "Lord")
    T.equal(args.find_by_name(list, "LORDL").name, "Lordly Rabbit")
    T.equal(args.find_by_name(list, "rabbit").name, "Lordly Rabbit")
    T.equal(args.find_by_name(list, "mandragora").name, "Mandragora Lord")
    T.equal(args.find_by_name(list, "a.b"), nil)
  end,
}
