-- Enemy Bar: a large HP bar for your target, with bars for the sub-target, a focus target and the monsters that are
-- after your party. A port of the Windower addon enemybar2 (mmckee, akaden) to vana-client, drawn in the look of
-- xivbar (Edeon): its themed frames and fills, its text, and fills that slide to their value.
--
-- The tracking of actions, enmity and effects, the colours, the places, the fills' movement and the command words
-- live in lib/ (plain Lua, tested under test/); this file is the glue to the client: the action and battle_message events, game.entity
-- and game.party for who is who, HUD images and texts for the bars, settings for the options, storage for the
-- places, chat for the output.
local Tracking = require("lib.tracking")
local look = require("lib.look")
local layout = require("lib.layout")
local ease = require("lib.ease")
local args = require("lib.args")

local PREFIX = "EnemyBar: "
-- The chat modes whose colours the lines take: the Windower logger's log and error colours.
local COLOUR, ERROR = 207, 167
-- hud.text's size is a multiple of the UI's text; the addon's sizes are points, and 12 of them make about one.
local POINTS = 12
local SMALL = 0.8
-- xivbar's colour for its numbers: the HP percentage takes it.
local NUMBER = { 253, 252, 250, 255 }
local FONTS = { ui = false, game = "game", regular = "regular", bold = "bold" }
-- The marker beside a bar whose monster is our target (1) or sub-target (2).
local INDICATOR = { { 255, 100, 100, 255 }, { 100, 100, 255, 255 } }
-- The texts, and which have their right edge at their place.
local TEXTS = { name = false, hp = true, action = true, tname = false, dist = true }

local function say(line)
  chat.add(PREFIX .. line, { colour = COLOUR })
end

local function warn(line)
  chat.add(PREFIX .. line, { colour = ERROR })
end

local function rgba(c, alpha)
  c = type(c) == "table" and c or {}
  return { c[1] or c.r or 255, c[2] or c.g or 255, c[3] or c.b or 255, alpha or c[4] or c.a or 255 }
end

--------------------------------------------------------------------------------------------------------------------
-- Who is who.
--------------------------------------------------------------------------------------------------------------------

local state = {
  setup = false,  -- setup mode: every bar shown with made-up values, and draggable
  focus = nil,    -- the focus target's server id
}
local me_id = game.player().id
local members = {}  -- server id -> 1 (our party), 2 or 3 (the alliance's others)

local function refresh_members()
  members = {}
  for _, m in ipairs(game.party()) do
    members[m.id] = m.party + 1
  end
end

local function name_of(record)
  return record and record.name or nil
end

local tracking = Tracking.new({
  now = os.time,
  entity = game.entity,
  me = function() return me_id end,
  members = function() return members end,
  names = {
    spell = function(id) return name_of(res.spell(id)) end,
    item = function(id) return name_of(res.item(id)) end,
    ability = function(id) return name_of(res.ability(id)) end,
    mob_skill = res.mob_skill,
  },
})

-- The sub-target cursor's pick while a sub-target prompt is up. A client that does not know the tag gives nil.
local function subtarget()
  local ok, e = pcall(game.entity_by_tag, "<st>")
  return ok and e or nil
end

-- Our target. While the sub-target cursor is in the world the client's target is that cursor's pick, and the
-- target it will give back is the player's main_target.
local function main_target(me, st)
  if st then return me.main_target and game.entity(me.main_target) or nil end
  return game.target()
end

--------------------------------------------------------------------------------------------------------------------
-- The bars: each a handful of HUD elements named "<bar>.<part>", created hidden and changed as things happen.
--------------------------------------------------------------------------------------------------------------------

local ui = {
  built = nil,  -- what the bars were built for: the screen and the settings' serial
  serial = 0,   -- bumped when a setting or a place changes
  k = 1,        -- window pixels per UI unit, times the Size setting
  theme = nil,  -- the theme's files and geometry
  steps = 0,    -- how many steps the fills move this frame
  o = nil,      -- the options, by bar
  bars = {},    -- every bar, in drawing order
  sets = {},    -- bar name -> its bars (one, or the aggro stack)
}
local drag  -- the set being dragged: { key, x, y } with the place it started at

local function options()
  local get = settings.get
  local o = {
    scale = tonumber(get("scale")) or 1,
    theme = tostring(get("theme")),
    font = FONTS[tostring(get("font")):lower()] or nil,
    count = get("aggro_count"),
    stack_dir = tostring(get("aggro_stack_dir")):lower(),
    stack_padding = get("aggro_stack_padding"),
  }
  for _, key in ipairs(args.BARS) do
    o[key] = {
      show = get(key .. "_show") and true or false,
      -- The setting is the frame's width; everything here works in the fill's.
      width = math.max(1, get(key .. "_width") - layout.EXTRA),
      colour = rgba(get(key .. "_colour")),
      font_size = get(key .. "_font_size"),
      show_dist = get(key .. "_show_dist") and true or false,
      show_target = get(key .. "_show_target") and true or false,
      show_target_icon = get(key .. "_show_target_icon") and true or false,
      show_action = get(key .. "_show_action") and true or false,
      show_debuff = get(key .. "_show_debuff") and true or false,
    }
  end
  return o
end

-- Keeps a place (window pixels on this screen) as its anchor: see layout.anchor.
local function save_place(key, x, y, screen)
  if type(storage.account.pos) ~= "table" then storage.account.pos = {} end
  local a = layout.anchor(x, y, ui.k, screen.width, screen.height)
  storage.account.pos[key] = { dx = a.dx, dy = a.dy }
end

-- A bar's place: where it was dragged or set, else the addon's default, kept on the screen. The second result is
-- true when the place was one kept in window pixels (0.2.0 and before) and has been turned into an anchor: those
-- pixels are taken as this screen's, since what screen they were dragged on was never kept.
local function place(key, screen)
  local width = ui.o[key].width
  local saved = type(storage.account.pos) == "table" and storage.account.pos[key]
  if type(saved) == "table" and tonumber(saved.dx) and tonumber(saved.dy) then
    local x, y = layout.anchored({ dx = tonumber(saved.dx), dy = tonumber(saved.dy) }, ui.k, screen.width, screen.height)
    return layout.clamp(x, y, width, ui.k, screen.width, screen.height)
  end
  if type(saved) == "table" and tonumber(saved.x) and tonumber(saved.y) then
    local x, y = layout.clamp(saved.x, saved.y, width, ui.k, screen.width, screen.height)
    save_place(key, x, y, screen)
    return x, y, true
  end
  return layout.default(key, width, ui.k, screen.width, screen.height)
end

local function part_id(bar, part)
  return bar.id .. "." .. part
end

-- Changes an element only when what it shows has changed.
local function put(bar, part, sig, fields)
  if bar.drawn[part] ~= sig then
    bar.drawn[part] = sig
    hud.set(part_id(bar, part), fields)
  end
end

local function move(bar, x, y)
  bar.x, bar.y = x, y
  bar.parts = layout.parts(x, y, bar.o.width, bar.o.font_size, ui.k, ui.theme)
  for part, p in pairs(bar.parts) do
    hud.set(part_id(bar, part), { x = p.x, y = p.y })
  end
end

local function hide(bar)
  if not bar.shown then return end
  bar.shown = false
  bar.drawn = {}
  for part in pairs(bar.parts) do
    hud.set(part_id(bar, part), { visible = false })
  end
end

local function on_grip(key)
  return function(_, e)
    if not state.setup then return end
    local set = ui.sets[key]
    if e.kind == "drag_start" then
      drag = { key = key, x = set[1].x, y = set[1].y }
    elseif (e.kind == "drag" or e.kind == "drag_end") and drag and drag.key == key then
      local x, y = drag.x + e.dx, drag.y + e.dy
      if input.modifiers().ctrl then x, y = layout.snap(x, y) end
      local screen = hud.screen()
      x, y = layout.clamp(x, y, ui.o[key].width, ui.k, screen.width, screen.height)
      for i, bar in ipairs(set) do
        move(bar, x, layout.stack(y, i, ui.o.stack_dir, ui.o.stack_padding, ui.k))
      end
      if e.kind == "drag_end" then
        save_place(key, x, y, screen)
        storage.save()
        drag = nil
      end
    end
  end
end

local function make_bar(key, id, x, y)
  local o = ui.o[key]
  local bar = { key = key, id = id, o = o, x = x, y = y, shown = false, drawn = {} }
  bar.parts = layout.parts(x, y, o.width, o.font_size, ui.k, ui.theme)
  local c, files = o.colour, ui.theme.images
  -- The frame is the theme's own colours, faded with the bar; the fill is grey, and takes the bar's colour.
  local frame = { 255, 255, 255, c[4] }
  local images = {
    indicator = { path = "img/target.png", colour = { 255, 50, 50, c[4] } },
    cap_l = { path = files.cap_l, colour = frame },
    bg = { path = files.bg, colour = frame },
    fg = { path = files.fg, colour = c, layer = 1 },
    cap_r = { path = files.cap_r, colour = frame },
    arrow = { path = "img/attention.png", colour = c, layer = 1 },
    status = { path = look.status_path("sleep"), layer = 1 },
  }
  for part, spec in pairs(images) do
    local p = bar.parts[part]
    spec.x, spec.y, spec.w, spec.h, spec.visible = p.x, p.y, p.w, p.h, false
    hud.image(part_id(bar, part), spec)
  end
  local size = o.font_size / POINTS * ui.o.scale
  for part, right in pairs(TEXTS) do
    local p = bar.parts[part]
    local small = part == "action" or part == "dist"
    hud.text(part_id(bar, part), { x = p.x, y = p.y, text = "", layer = 2, visible = false, font = ui.o.font,
      size = small and size * SMALL or size, align = right and "right" or "left", colour = NUMBER,
      outline = ui.theme.stroke, outline_width = 2 })
  end
  local g = bar.parts.grip
  hud.rect(part_id(bar, "grip"), { x = g.x, y = g.y, w = g.w, h = g.h, colour = { 0, 0, 0, 1 }, layer = 3,
    visible = false, tip = "Drag to move. Hold Ctrl to snap to a grid." })
  hud.on(part_id(bar, "grip"), on_grip(key))
  return bar
end

-- Creates every bar, hidden, for this screen and these settings.
local function build(screen)
  hud.clear()
  ui.o = options()
  ui.k = screen.ui_scale * ui.o.scale
  ui.theme = layout.theme(ui.o.theme)
  ui.bars, ui.sets = {}, {}
  local converted = false
  for _, key in ipairs(args.BARS) do
    local x, y, was_pixels = place(key, screen)
    converted = converted or was_pixels
    local set = {}
    for i = 1, key == "aggro" and ui.o.count or 1 do
      local id = key == "aggro" and (key .. i) or key
      set[i] = make_bar(key, id, x, layout.stack(y, i, ui.o.stack_dir, ui.o.stack_padding, ui.k))
      ui.bars[#ui.bars + 1] = set[i]
    end
    ui.sets[key] = set
  end
  if converted then storage.save() end
end

-- Draws a bar from a view: { id, name, hpp, dist, target_type, action, enmity = { name, colour }, status, tint }.
local function show(bar, v)
  local o = bar.o
  -- The fill slides to a new value, as xivbar's do; a bar that has just appeared, or taken another monster, starts
  -- at the value.
  local full = ease.target(v.hpp, o.width)
  if bar.shown and bar.entity == v.id then
    bar.fill = ease.advance(bar.fill, full, o.width, ui.steps)
  else
    bar.fill = full
  end
  bar.entity = v.id
  bar.shown = true
  local on = "1"
  put(bar, "cap_l", on, { visible = true })
  put(bar, "bg", on, { visible = true })
  put(bar, "cap_r", on, { visible = true })
  put(bar, "grip", tostring(state.setup), { visible = state.setup })

  local fill = bar.fill * ui.k
  put(bar, "fg", tostring(fill), { visible = fill > 0, w = math.max(1, fill) })

  local tint = v.tint
  local tint_sig = table.concat(tint, ",")
  put(bar, "name", v.name .. "|" .. tint_sig, { visible = true, text = v.name, colour = tint })
  put(bar, "hp", tostring(v.hpp), { visible = true, text = v.hpp .. "%" })

  if o.show_dist then
    local dist = ("%.1f'"):format(v.dist)
    put(bar, "dist", dist, { visible = true, text = dist })
  else
    put(bar, "dist", "", { visible = false })
  end

  local indicator = o.show_target_icon and v.target_type and INDICATOR[v.target_type]
  if indicator then
    put(bar, "indicator", tostring(v.target_type), { visible = true, colour = indicator })
  else
    put(bar, "indicator", "", { visible = false })
  end

  if v.action and o.show_action then
    put(bar, "action", v.action .. "|" .. tint_sig, { visible = true, text = v.action, colour = tint })
  else
    put(bar, "action", "", { visible = false })
  end

  -- The icon of what holds the monster stands where its target's name would.
  local status = o.show_debuff and v.status or nil
  if status then
    put(bar, "status", status, { visible = true, path = look.status_path(status), w = bar.parts.status.w,
      h = bar.parts.status.h })
  else
    put(bar, "status", "", { visible = false })
  end
  local enmity = not status and o.show_target and v.enmity or nil
  if enmity then
    local colour = enmity.colour or o.colour
    local sig = enmity.name .. "|" .. table.concat(colour, ",")
    put(bar, "arrow", sig, { visible = true, colour = colour })
    put(bar, "tname", sig, { visible = true, text = enmity.name, colour = colour })
  else
    put(bar, "arrow", "", { visible = false })
    put(bar, "tname", "", { visible = false })
  end
end

--------------------------------------------------------------------------------------------------------------------
-- What each bar shows.
--------------------------------------------------------------------------------------------------------------------

local function view(target, me, t, st)
  local v = { id = target.id, name = target.name or "", hpp = target.hpp or 0, dist = Tracking.distance(me, target) }
  if t and t.id == target.id then
    v.target_type = 1
  elseif st and st.id == target.id then
    v.target_type = 2
  end
  local action = tracking.actions[target.id]
  if action and not action.complete then v.action = action.name end

  -- Who it is after: whoever a monster last acted on, or what a player has targeted.
  local enmity = tracking.enmity[target.id]
  local after
  if enmity and enmity.pc then
    after = game.entity(enmity.pc)
  elseif target.kind == "player" and target.target_index then
    after = game.entity(target.target_index)
  end
  if after then v.enmity = { name = after.name or "", colour = look.tint(tracking, after, me_id) } end

  v.status = look.status(tracking.debuffs[target.id])
  v.tint = look.tint(tracking, target, me_id)
  return v
end

local function update(bar, v)
  if v and bar.o.show then show(bar, v) else hide(bar) end
end

local tick = ease.clock()

events.on("frame", function(dt)
  ui.steps = tick(dt or 0)
  local screen = hud.screen()
  local built = table.concat({ screen.width, screen.height, screen.ui_scale, ui.serial }, "|")
  if ui.built ~= built then
    ui.built = built
    build(screen)
  end
  if state.setup then
    for _, bar in ipairs(ui.bars) do update(bar, look.demo(bar.key)) end
    return
  end
  -- Nothing shows during an event (a cutscene, NPC talk), as the addon hid on status 4.
  local me = game.player()
  if not me or game.info().event then
    for _, bar in ipairs(ui.bars) do hide(bar) end
    return
  end
  local st = subtarget()
  local t = main_target(me, st)
  local focus = state.focus and game.entity(state.focus) or nil
  update(ui.sets.target[1], t and view(t, me, t, st))
  update(ui.sets.subtarget[1], st and view(st, me, t, st))
  update(ui.sets.focustarget[1], focus and view(focus, me, t, st))
  local aggro = ui.o.aggro.show and tracking:ordered_aggro() or {}
  for i, bar in ipairs(ui.sets.aggro) do
    update(bar, aggro[i] and view(aggro[i], me, t, st))
  end
end)

events.on("action", function(a) tracking:on_action(a) end)
events.on("battle_message", function(_, target, message, param) tracking:on_message(target, message, param) end)
events.on("party_change", refresh_members)
events.on("zone_change", function()
  tracking:reset()
  refresh_members()
end)
events.on("settings_changed", function() ui.serial = ui.serial + 1 end)
timer.every(1, function() tracking:clean() end)
refresh_members()

--------------------------------------------------------------------------------------------------------------------
-- //eb
--------------------------------------------------------------------------------------------------------------------

local HELP = {
  "Enemy Bar - Command List:",
  "1. set/s pos [target/t/subtarget/st/focustarget/ft/aggro/a/all] [x] [y] - places a bar, in window pixels",
  "    from the top left of this screen (the place is kept from the bottom middle, so it holds on any screen)",
  "    the other settings (font, font_size, color, width, count, show, show_target_icon, show_debuff, show_dist,",
  "    show_action, show_target, stack_dir, stack_padding) are in the Mods window; set [setting] [bar] [value]",
  "    gives the /lua set line that changes one",
  "2. focustarget/ft/f (player_name or id or blank or clear) - a bar for a particular player or monster, by name,",
  "    by id, or your current target (blank); clear takes it away",
  "3. setup/demo/debug/test (on/off) - toggles setup mode: test versions of every bar, each one draggable",
  "4. help/h/manual/man - shows this menu.",
}

local function set_command(words)
  local parsed = args.set(words)
  if parsed.error then return warn(parsed.error) end
  if parsed.setting == "pos" then
    local screen = hud.screen()
    for _, key in ipairs(args.bars(parsed.bar)) do
      save_place(key, parsed.value.x, parsed.value.y, screen)
    end
    storage.save()
    ui.serial = ui.serial + 1
    say(('"pos" updated for "%s" bar'):format(parsed.bar))
    return
  end
  -- The addon wrote its own settings file; a vana-client mod's settings are the player's to change.
  say(('"%s" is a setting of the mod: change it in the Mods window, or type'):format(parsed.setting))
  for _, line in ipairs(args.lua_set(mod.id, parsed)) do say("  " .. line) end
end

local function focus_on(e, missing)
  if e then
    state.focus = e.id
    say(('focus target is now "%s"'):format(e.name or ""))
  else
    warn(missing)
  end
end

local function focus_command(words)
  local word = words[1]
  if not word then
    focus_on(game.target(), "no target selected to focustarget")
  elseif word:lower() == "clear" then
    state.focus = nil
    say("focus target is now off")
  elseif tonumber(word) then
    local id = math.floor(tonumber(word))
    focus_on(id >= 0 and game.entity(id) or nil, "could not find a target with that ID")
  else
    focus_on(args.find_by_name(game.entities(), table.concat(words, " ")), "could not find a target by that name")
  end
end

local function setup_command(words)
  local on = words[1] and args.boolean(words[1])
  if on == nil then on = not state.setup end
  state.setup = on
  drag = nil
  say(('setup mode is now "%s"'):format(on and "on" or "off"))
end

local function command(c, ...)
  local words = { ... }
  c = c and c:lower()
  if c and args.SET[c] then
    set_command(words)
  elseif c and args.FOCUS[c] then
    focus_command(words)
  elseif c and args.SETUP[c] then
    setup_command(words)
  else
    for _, line in ipairs(HELP) do say(line) end
  end
end

commands.register("enemybar", command)
commands.register("eb", command)
