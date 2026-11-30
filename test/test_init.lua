-- init.lua run against stand-ins for the client's API (in its own environment, so nothing leaks into the other
-- tests): a HUD that records its elements, the little zone of test/world.lua, and frames the test runs.
local T = require("test.t")
local W = require("test.world")

-- Widths are the frames': fills of 600, 300, 250 and 180.
local BAR = { show = true, width = 609, colour = { 255, 0, 0, 255 }, font_size = 14, show_dist = false,
  show_target = false, show_target_icon = false, show_action = false, show_debuff = false }
local DEFAULTS = { scale = 1, theme = "ffxiv", font = "UI", aggro_count = 6, aggro_stack_dir = "Down", aggro_stack_padding = 27 }
for _, bar in ipairs({ "target", "subtarget", "focustarget", "aggro" }) do
  for key, v in pairs(BAR) do DEFAULTS[bar .. "_" .. key] = v end
end
DEFAULTS.subtarget_width, DEFAULTS.focustarget_width, DEFAULTS.aggro_width = 309, 259, 189
DEFAULTS.aggro_show = false

local function client(opts)
  opts = opts or {}
  local w = W.new()
  local c = { w = w, hud = {}, lines = {}, settings = {}, account = opts.account or {}, event = false, target = nil,
    subtarget = nil, ctrl = false, saved = 0, screen = { width = 1920, height = 1080, ui_scale = 1 } }
  for k, v in pairs(DEFAULTS) do c.settings[k] = v end
  for k, v in pairs(opts.settings or {}) do c.settings[k] = v end
  local handlers, registered, hud_on, timers = {}, {}, {}, {}

  local function element(kind)
    return function(id, spec)
      local copy = { kind = kind }
      for k, v in pairs(spec) do copy[k] = v end
      c.hud[id] = copy
    end
  end

  local env = setmetatable({
    os = setmetatable({ time = function() return w.time end }, { __index = os }),
    mod = { id = "enemybar2" },
    chat = { add = function(text) c.lines[#c.lines + 1] = text end },
    commands = { register = function(name, fn) registered[name] = fn end },
    settings = { get = function(key)
      assert(DEFAULTS[key] ~= nil, "no setting " .. key)
      return c.settings[key]
    end },
    storage = { account = c.account, save = function() c.saved = c.saved + 1 end },
    events = { on = function(name, fn)
      handlers[name] = handlers[name] or {}
      table.insert(handlers[name], fn)
    end },
    timer = { every = function(_, fn) timers[#timers + 1] = fn end },
    input = { modifiers = function() return { ctrl = c.ctrl } end },
    hud = {
      image = element("image"), text = element("text"), rect = element("rect"),
      set = function(id, fields)
        local el = assert(c.hud[id], "hud.set on an unknown element " .. id)
        for k, v in pairs(fields) do el[k] = v end
      end,
      on = function(id, fn) hud_on[id] = fn end,
      clear = function() c.hud, hud_on = {}, {} end,
      screen = function() return c.screen end,
    },
    res = {
      spell = function(id) return { name = w.world.names.spell(id) } end,
      item = function(id) return { name = w.world.names.item(id) } end,
      ability = function(id) return { name = w.world.names.ability(id) } end,
      mob_skill = w.world.names.mob_skill,
    },
    game = {
      player = function()
        -- The 3D prompt makes its pick the target; main_target is the one it gives back.
        local me = {}
        for k, v in pairs(w.entities[W.ME]) do me[k] = v end
        me.main_target = c.target
        return me
      end,
      info = function() return { event = c.event } end,
      entity = w.entity,
      entities = function()
        local list = {}
        for _, e in pairs(w.entities) do list[#list + 1] = e end
        table.sort(list, function(a, b) return a.id < b.id end)
        return list
      end,
      target = function()
        local id = c.subtarget or c.target
        return id and w.entities[id]
      end,
      entity_by_tag = function(tag)
        assert(tag == "<st>", tag)
        return c.subtarget and w.entities[c.subtarget]
      end,
      party = function()
        return { { id = W.ME, party = 0 }, { id = W.FRIEND, party = 0 }, { id = W.ALLY, party = 1 } }
      end,
    },
  }, { __index = _G })

  local function fire(name, ...)
    for _, fn in ipairs(handlers[name] or {}) do fn(...) end
  end
  c.fire = fire
  function c.frame() fire("frame", 1 / 60) end
  function c.second()
    w.time = w.time + 1
    for _, fn in ipairs(timers) do fn() end
  end
  function c.set(key, value)
    c.settings[key] = value
    fire("settings_changed", key, value)
  end
  function c.run(line)
    local words = {}
    for word in line:gmatch("%S+") do words[#words + 1] = word end
    local fn = assert(registered[table.remove(words, 1)], "no such command")
    c.lines = {}
    fn(table.unpack(words))
  end
  function c.drag(id, kind, dx, dy)
    assert(hud_on[id], "no handler on " .. id)(id, { kind = kind, dx = dx or 0, dy = dy or 0 })
  end
  -- Whether a bar is on screen, by its body.
  function c.shown(bar) return c.hud[bar .. ".bg"].visible end

  for name in pairs(package.loaded) do
    if name:match("^lib%.") then package.loaded[name] = nil end
  end
  assert(loadfile("init.lua", "t", env))()
  return c
end

return {
  ["the target bar shows the target's name, HP and whose it is"] = function()
    local c = client()
    c.frame()
    T.equal(c.shown("target"), false)
    c.target = W.MOB
    c.w.entities[W.MOB].hpp = 50
    c.frame()
    T.equal(c.shown("target"), true)
    T.equal({ c.hud["target.name"].text, c.hud["target.name"].colour }, { "Mob", { 230, 230, 138 } })
    T.equal({ c.hud["target.hp"].text, c.hud["target.hp"].colour, c.hud["target.hp"].align },
      { "50%", { 253, 252, 250, 255 }, "right" })
    -- xivbar's frame in three pieces: the left end with its label, the stretched middle, the right end.
    T.equal({ c.hud["target.cap_l"].path, c.hud["target.cap_l"].x, c.hud["target.cap_l"].w, c.hud["target.cap_l"].h },
      { "img/themes/ffxiv/cap_l.png", 655, 29, 24 })
    T.equal({ c.hud["target.bg"].x, c.hud["target.bg"].y, c.hud["target.bg"].w }, { 684, 750, 569 })
    T.equal({ c.hud["target.cap_r"].x, c.hud["target.cap_r"].w }, { 1253, 11 })
    T.equal({ c.hud["target.fg"].x, c.hud["target.fg"].y, c.hud["target.fg"].w, c.hud["target.fg"].h,
      c.hud["target.fg"].colour }, { 659, 752, 300, 8, { 255, 0, 0, 255 } })
    T.equal(c.hud["target.name"].outline, { 80, 70, 30, 150 })
    T.equal({ c.hud["target.dist"].visible, c.hud["target.action"].visible, c.hud["target.arrow"].visible,
      c.hud["target.status"].visible, c.hud["target.indicator"].visible, c.hud["target.grip"].visible },
      { false, false, false, false, false, false })
    c.target = nil
    c.frame()
    T.equal({ c.shown("target"), c.hud["target.name"].visible, c.hud["target.fg"].visible }, { false, false, false })
  end,

  ["the fill slides to a new value, and starts at the value for a new target"] = function()
    local c = client()
    c.target = W.MOB
    c.frame()
    T.equal(c.hud["target.fg"].w, 600)
    c.w.entities[W.MOB].hpp = 50
    c.frame()
    -- A tenth of the way from 600 to 300.
    T.equal({ c.hud["target.fg"].w, c.hud["target.hp"].text }, { 570, "50%" })
    for _ = 1, 200 do c.frame() end
    T.equal(c.hud["target.fg"].w, 300)
    c.target = W.MOB2
    c.frame()
    T.equal(c.hud["target.fg"].w, 600)
    -- A bar that comes back starts at the value too.
    c.target = nil
    c.frame()
    c.w.entities[W.MOB2].hpp = 10
    c.target = W.MOB2
    c.frame()
    T.equal(c.hud["target.fg"].w, 60)
  end,

  ["the theme changes the art, the outline and where the name starts"] = function()
    local c = client({ settings = { theme = "ffxiv-legacy" } })
    c.target = W.MOB
    c.frame()
    T.equal({ c.hud["target.cap_l"].path, c.hud["target.cap_l"].x, c.hud["target.fg"].path, c.hud["target.fg"].x },
      { "img/themes/ffxiv-legacy/cap_l.png", 644, "img/themes/ffxiv-legacy/fill.png", 659 })
    T.equal({ c.hud["target.name"].outline, c.hud["target.name"].x }, { { 50, 50, 50, 200 }, 679 })
    c.set("theme", "ffxi")
    c.frame()
    T.equal({ c.hud["target.bg"].path, c.hud["target.name"].x }, { "img/themes/ffxi/body.png", 674 })
    c.set("theme", "nonesuch")
    c.frame()
    T.equal(c.hud["target.cap_r"].path, "img/themes/ffxiv/cap_r.png")
  end,

  ["a bar's colour tints its fill and fades its frame"] = function()
    local c = client({ settings = { target_colour = { 10, 20, 30, 128 } } })
    c.target = W.MOB
    c.frame()
    T.equal({ c.hud["target.fg"].colour, c.hud["target.bg"].colour, c.hud["target.cap_r"].colour },
      { { 10, 20, 30, 128 }, { 255, 255, 255, 128 }, { 255, 255, 255, 128 } })
  end,

  ["a dead target has an empty bar and a grey name"] = function()
    local c = client()
    c.target = W.MOB
    c.w.entities[W.MOB].hpp = 0
    c.frame()
    T.equal({ c.hud["target.fg"].visible, c.hud["target.name"].colour }, { false, { 155, 155, 155 } })
  end,

  ["the options add the distance, the action, the marker and who it is after"] = function()
    local c = client({ settings = { target_show_dist = true, target_show_action = true, target_show_target = true,
      target_show_target_icon = true } })
    c.target = W.MOB
    c.fire("action", W.action(W.MOB, 8, 24931, { { W.FRIEND, 327, 144 } }))
    c.frame()
    T.equal({ c.hud["target.dist"].visible, c.hud["target.dist"].text }, { true, "10.0'" })
    T.equal({ c.hud["target.action"].visible, c.hud["target.action"].text }, { true, "Fire" })
    T.equal({ c.hud["target.tname"].visible, c.hud["target.tname"].text, c.hud["target.tname"].colour },
      { true, "Friend", { 102, 255, 255 } })
    T.equal({ c.hud["target.arrow"].visible, c.hud["target.indicator"].visible, c.hud["target.indicator"].colour },
      { true, true, { 255, 100, 100, 255 } })
    c.fire("action", W.action(W.MOB, 4, 144, { { W.FRIEND, 2, 80 } }))
    c.frame()
    T.equal(c.hud["target.action"].visible, false)
  end,

  ["a player's bar shows the player's own target"] = function()
    local c = client({ settings = { target_show_target = true } })
    c.target = W.STRANGER
    c.w.entities[W.STRANGER].target_index = 0x010
    c.frame()
    T.equal({ c.hud["target.tname"].text, c.hud["target.name"].colour }, { "Mob", { 255, 255, 255 } })
  end,

  ["the icon of what holds a monster takes the place of its target"] = function()
    local c = client({ settings = { target_show_debuff = true, target_show_target = true } })
    c.target = W.MOB
    c.fire("action", W.action(W.MOB, 1, 0, { { W.ME } }))
    c.fire("action", W.action(W.ME, 4, 253, { { W.MOB, 236, 2 } }))
    c.frame()
    T.equal({ c.hud["target.status"].visible, c.hud["target.status"].path }, { true, "img/icons/sleep.png" })
    T.equal({ c.hud["target.arrow"].visible, c.hud["target.tname"].visible }, { false, false })
    c.fire("battle_message", W.ME, W.MOB, 204, 2, 0)
    c.frame()
    T.equal({ c.hud["target.status"].visible, c.hud["target.tname"].visible }, { false, true })
  end,

  ["the sub-target bar follows the sub-target cursor"] = function()
    local c = client({ settings = { subtarget_show_target_icon = true } })
    c.target, c.subtarget = W.MOB, W.FRIEND
    c.frame()
    T.equal({ c.shown("subtarget"), c.hud["subtarget.name"].text }, { true, "Friend" })
    -- The target bar keeps the target the prompt will give back.
    T.equal({ c.hud["target.name"].text, c.hud["target.hp"].text }, { "Mob", "100%" })
    c.target = nil
    c.frame()
    T.equal({ c.shown("target"), c.shown("subtarget") }, { false, true })
    T.equal(c.hud["subtarget.indicator"].colour, { 100, 100, 255, 255 })
    T.equal({ c.hud["subtarget.bg"].x, c.hud["subtarget.bg"].y, c.hud["subtarget.bg"].w }, { 709, 700, 269 })
  end,

  ["the focus target is set by name, id or target, and cleared"] = function()
    local c = client()
    c.run("eb ft")
    T.equal(c.lines, { "EnemyBar: no target selected to focustarget" })
    c.target = W.MOB
    c.run("eb ft")
    T.equal(c.lines, { 'EnemyBar: focus target is now "Mob"' })
    c.target = nil
    c.frame()
    T.equal({ c.shown("focustarget"), c.hud["focustarget.name"].text }, { true, "Mob" })
    c.run("enemybar focustarget mob three")
    T.equal(c.lines, { 'EnemyBar: focus target is now "Mob Three"' })
    c.run("eb f " .. W.FRIEND)
    T.equal(c.lines, { 'EnemyBar: focus target is now "Friend"' })
    c.run("eb f nobody")
    T.equal(c.lines, { "EnemyBar: could not find a target by that name" })
    c.run("eb f 12345")
    T.equal(c.lines, { "EnemyBar: could not find a target with that ID" })
    c.frame()
    T.equal(c.hud["focustarget.name"].text, "Friend")
    c.run("eb ft clear")
    c.frame()
    T.equal({ c.lines, c.shown("focustarget") }, { { "EnemyBar: focus target is now off" }, false })
  end,

  ["the aggro stack lists the monsters after us, lowest HP first"] = function()
    local c = client({ settings = { aggro_show = true, aggro_count = 2 } })
    T.equal(c.hud["aggro3.bg"], nil)
    for _, mob in ipairs({ W.MOB, W.MOB2, W.MOB3 }) do c.fire("action", W.action(mob, 1, 0, { { W.ME } })) end
    c.w.entities[W.MOB].hpp, c.w.entities[W.MOB2].hpp, c.w.entities[W.MOB3].hpp = 90, 30, 60
    c.frame()
    T.equal({ c.hud["aggro1.name"].text, c.hud["aggro2.name"].text }, { "Mob Two", "Mob Three" })
    T.equal({ c.hud["aggro1.hp"].text, c.hud["aggro2.hp"].text }, { "30%", "60%" })
    T.equal({ c.hud["aggro1.bg"].y, c.hud["aggro2.bg"].y }, { 550, 577 })
    c.w.entities[W.MOB2].hpp = 0
    for _ = 1, 4 do c.second() end
    c.frame()
    T.equal({ c.hud["aggro1.name"].text, c.hud["aggro2.name"].text }, { "Mob Three", "Mob" })
    c.fire("zone_change", 100, 101)
    c.frame()
    T.equal({ c.shown("aggro1"), c.shown("aggro2") }, { false, false })
  end,

  ["a bar switched off stays hidden, and events hide them all"] = function()
    local c = client({ settings = { target_show = false } })
    c.target = W.MOB
    c.frame()
    T.equal(c.shown("target"), false)
    c.set("target_show", true)
    c.frame()
    T.equal(c.shown("target"), true)
    c.event = true
    c.frame()
    T.equal(c.shown("target"), false)
  end,

  ["setup mode shows every bar with test values, each one draggable"] = function()
    local c = client({ settings = { aggro_show = true, target_show_action = true, target_show_target = true } })
    c.run("eb setup")
    T.equal(c.lines, { 'EnemyBar: setup mode is now "on"' })
    c.frame()
    T.equal({ c.hud["target.name"].text, c.hud["subtarget.name"].text, c.hud["focustarget.name"].text,
      c.hud["aggro6.name"].text },
      { "Target Name", "Subtarget Name", "Focus Target Name", "Aggro Target Name" })
    T.equal({ c.hud["target.hp"].text, c.hud["aggro6.hp"].text }, { "79%", "47%" })
    T.equal({ c.hud["target.action"].text, c.hud["target.tname"].text, c.hud["target.grip"].visible },
      { "Action Name", "Mob Target", true })
    c.run("eb setup off")
    c.frame()
    T.equal({ c.lines, c.shown("target"), c.hud["target.grip"].visible },
      { { 'EnemyBar: setup mode is now "off"' }, false, false })
  end,

  ["a drag moves a bar and its place is kept; Ctrl snaps it"] = function()
    local c = client({ settings = { aggro_show = true } })
    c.run("eb setup on")
    c.frame()
    c.drag("target.grip", "drag_start")
    c.drag("target.grip", "drag", 13, -7)
    T.equal({ c.hud["target.cap_l"].x, c.hud["target.cap_l"].y, c.hud["target.name"].x }, { 668, 743, 696 })
    c.ctrl = true
    c.drag("target.grip", "drag_end", 13, -7)
    T.equal({ c.hud["target.cap_l"].x, c.hud["target.cap_l"].y }, { 660, 740 })
    T.equal({ c.account.pos.target, c.saved }, { { dx = -300.0, dy = -340.0 }, 1 })
    c.ctrl = false
    -- The whole aggro stack moves with any of its bars.
    c.drag("aggro3.grip", "drag_start")
    c.drag("aggro3.grip", "drag_end", 100, 50)
    T.equal({ c.hud["aggro1.cap_l"].x, c.hud["aggro1.cap_l"].y, c.hud["aggro3.cap_l"].y }, { 450, 600, 654 })
    T.equal(c.account.pos.aggro, { dx = -510.0, dy = -480.0 })
  end,

  ["a drag outside setup mode does nothing"] = function()
    local c = client()
    c.target = W.MOB
    c.frame()
    c.drag("target.grip", "drag_start")
    c.drag("target.grip", "drag_end", 50, 50)
    T.equal({ c.hud["target.cap_l"].x, c.account.pos }, { 655, nil })
  end,

  ["a place kept in pixels is used, kept on the screen, and turned into an anchor"] = function()
    local c = client({ account = { pos = { target = { x = 100, y = 200 }, subtarget = { x = 5000, y = 5000 } } } })
    c.frame()
    T.equal({ c.hud["target.cap_l"].x, c.hud["target.cap_l"].y }, { 100, 200 })
    T.equal({ c.hud["subtarget.cap_l"].x, c.hud["subtarget.cap_l"].y }, { 1920 - 320, 1080 - 24 })
    T.equal({ c.account.pos, c.saved },
      { { target = { dx = -860.0, dy = -880.0 }, subtarget = { dx = 640.0, dy = -24.0 } }, 1 })
    c.frame()
    T.equal(c.saved, 1)
  end,

  ["a place holds from the bottom middle on another screen, left ends in line"] = function()
    local c = client({ account = { pos = { target = { dx = -230, dy = -100 }, subtarget = { dx = -230, dy = -140 } } } })
    c.frame()
    T.equal({ c.hud["target.cap_l"].x, c.hud["target.cap_l"].y, c.hud["subtarget.cap_l"].x }, { 730, 980, 730 })
    c.screen = { width = 6144, height = 3456, ui_scale = 2.5 }
    c.frame()
    T.equal({ c.hud["target.cap_l"].x, c.hud["target.cap_l"].y }, { 3072 - 575, 3456 - 250 })
    T.equal({ c.hud["subtarget.cap_l"].x, c.hud["subtarget.cap_l"].y }, { 3072 - 575, 3456 - 350 })
    T.equal(c.saved, 0)
  end,

  ["set pos places bars; other settings give the line to type"] = function()
    local c = client()
    c.frame()
    c.run("eb set pos t 300 400")
    T.equal(c.lines, { 'EnemyBar: "pos" updated for "target" bar' })
    c.frame()
    T.equal({ c.hud["target.cap_l"].x, c.hud["target.cap_l"].y, c.account.pos.target }, { 300, 400, { dx = -660.0, dy = -680.0 } })
    c.run("eb s width st 400")
    T.equal(c.lines, { 'EnemyBar: "width" is a setting of the mod: change it in the Mods window, or type',
      "EnemyBar:   /lua set enemybar2 subtarget_width 400" })
    c.run("eb set width nobody 400")
    T.equal(c.lines, { 'EnemyBar: Unknown bar name: "nobody"' })
  end,

  ["the scale and the screen size every bar"] = function()
    local c = client({ settings = { scale = 2 } })
    c.target = W.MOB
    c.frame()
    T.equal({ c.hud["target.cap_l"].x, c.hud["target.fg"].w, c.hud["target.bg"].h }, { 351, 1200, 48 })
    c.screen = { width = 3840, height = 2160, ui_scale = 2 }
    c.frame()
    T.equal({ c.hud["target.cap_l"].x, c.hud["target.cap_l"].y, c.hud["target.fg"].w }, { 702, 2064, 2400 })
  end,

  ["help lists the commands"] = function()
    local c = client()
    c.run("eb help")
    T.equal(c.lines[1], "EnemyBar: Enemy Bar - Command List:")
    T.equal(#c.lines, 10)
    c.run("eb")
    T.equal(#c.lines, 10)
  end,
}
