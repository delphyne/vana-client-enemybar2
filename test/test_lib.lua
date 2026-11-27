-- lib/look.lua, lib/layout.lua and lib/args.lua.
local T = require("test.t")
local Tracking = require("lib.tracking")
local look = require("lib.look")
local layout = require("lib.layout")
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

  ["a bar's pieces sit where the addon put them"] = function()
    local p = layout.parts(650, 750, 600, 14, 1)
    T.equal(p.cap_l, { x = 650, y = 750, w = 1, h = 12 })
    T.equal(p.bg, { x = 651, y = 750, w = 600, h = 12 })
    T.equal(p.fg, p.bg)
    T.equal(p.cap_r, { x = 1251, y = 750, w = 1, h = 12 })
    T.equal(p.indicator, { x = 634, y = 750, w = 12, h = 12 })
    T.equal(p.name, { x = 656, y = 753 })
    T.equal(p.action, { x = 1244, y = 738 })
    T.equal(p.arrow, { x = 1258, y = 750, w = 12, h = 12 })
    T.equal(p.tname, { x = 1274, y = 745 })
    T.equal(p.dist, { x = 630, y = 747 })
    T.equal(p.status, { x = 1254, y = 750, w = 18, h = 12 })
  end,

  ["the scale sizes a bar from its corner, and nothing goes below zero"] = function()
    local p = layout.parts(100, 100, 200, 12, 2)
    T.equal(p.bg, { x = 102, y = 100, w = 400, h = 24 })
    T.equal(p.cap_r, { x = 502, y = 100, w = 2, h = 24 })
    p = layout.parts(0, 0, 200, 12, 1)
    T.equal({ p.indicator.x, p.dist.x, p.action.y }, { 0, 0, 0 })
  end,

  ["the default places are the addon's, scaled and kept on the screen"] = function()
    T.equal({ layout.default("target", 600, 1, 1920, 1080) }, { 650, 750 })
    T.equal({ layout.default("aggro", 180, 2, 3840, 2160) }, { 700, 1100 })
    T.equal({ layout.default("target", 600, 1, 1000, 600) }, { 398, 588 })
    T.equal({ layout.clamp(-5, -5, 100, 1, 800, 600) }, { 0, 0 })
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
