-- lib/tracking.lua: actions, enmity and effects, from the server's actions.
local T = require("test.t")
local Tracking = require("lib.tracking")
local W = require("test.world")

local action = W.action

local function setup()
  local w = W.new()
  return Tracking.new(w.world), w
end

return {
  ["a party is us, the members, and their pets and trusts"] = function()
    local t = setup()
    T.equal({ t:ally(W.ME), t:ally(W.FRIEND), t:ally(W.ALLY), t:ally(W.PET), t:ally(W.TRUST) }, { 1, 1, 2, 1, 1 })
    T.equal({ t:ally(W.STRANGER), t:ally(W.MOB), t:ally(0x7777) }, {})
  end,

  ["monsters and NPCs are npcs; players, their pets and trusts are not"] = function()
    local t = setup()
    T.equal({ t:is_npc(W.MOB), t:is_npc(W.NPC) }, { true, true })
    T.equal({ t:is_npc(W.ME), t:is_npc(W.STRANGER), t:is_npc(W.PET), t:is_npc(W.TRUST) }, { false, false, false, false })
    T.equal(t:is_npc(0x7777), nil)
  end,

  ["a monster's own pet is still a monster"] = function()
    local t, w = setup()
    w.entities[W.MOB2].master = 0x010
    T.equal(t:is_npc(W.MOB2), true)
  end,

  ["a monster that acts on one of ours is after them"] = function()
    local t = setup()
    t:on_action(action(W.MOB, 1, 0, { { W.FRIEND } }))
    T.equal(t.enmity[W.MOB], { pc = W.FRIEND, mob = W.MOB, time = 1000 })
  end,

  ["a monster's first target is the one it chose"] = function()
    local t = setup()
    t:on_action(action(W.MOB, 11, 257, { { W.STRANGER }, { W.FRIEND }, { W.ME } }))
    T.equal(t.enmity[W.MOB].pc, W.FRIEND)
  end,

  ["acting on an untracked monster makes it ours; a tracked one keeps its choice"] = function()
    local t = setup()
    t:on_action(action(W.ME, 1, 0, { { W.MOB } }))
    T.equal(t.enmity[W.MOB].pc, W.ME)
    t:on_action(action(W.FRIEND, 1, 0, { { W.MOB } }))
    T.equal(t.enmity[W.MOB].pc, W.ME)
    t:on_action(action(W.MOB, 1, 0, { { W.FRIEND } }))
    T.equal(t.enmity[W.MOB].pc, W.FRIEND)
  end,

  ["an area action tracks every monster it hits"] = function()
    local t = setup()
    t:on_action(action(W.ME, 4, 144, { { W.MOB }, { W.MOB2 } }))
    T.equal({ t.enmity[W.MOB].pc, t.enmity[W.MOB2].pc }, { W.ME, W.ME })
  end,

  ["strangers and their monsters are nothing to us"] = function()
    local t = setup()
    t:on_action(action(W.STRANGER, 1, 0, { { W.MOB } }))
    t:on_action(action(W.MOB, 1, 0, { { W.STRANGER } }))
    t:on_action(action(W.ME, 4, 1, { { W.FRIEND } }))
    T.equal(t.enmity, {})
  end,

  ["a pet's fight counts as its master's party's"] = function()
    local t = setup()
    t:on_action(action(W.MOB, 1, 0, { { W.PET } }))
    T.equal(t.enmity[W.MOB].pc, W.PET)
  end,

  ["a spell is named when it starts and completes when it lands"] = function()
    local t = setup()
    t:on_action(action(W.MOB, 8, 24931, { { W.ME, 327, 144 } }))
    T.equal(t.actions[W.MOB], { actor = W.MOB, target = W.ME, name = "Fire", complete = false, time = 1000 })
    t:on_action(action(W.MOB, 4, 144, { { W.ME, 2, 55 } }))
    T.equal({ t.actions[W.MOB].name, t.actions[W.MOB].complete }, { "Fire", true })
  end,

  ["an interrupted start clears the action"] = function()
    local t = setup()
    t:on_action(action(W.MOB, 8, 24931, { { W.ME, 327, 144 } }))
    t:on_action(action(W.MOB, 8, 28787, { { W.MOB, 0, 144 } }))
    T.equal(t.actions[W.MOB], nil)
  end,

  ["each kind of action finds its name"] = function()
    local t = setup()
    t:on_action(action(W.MOB, 7, 24931, { { W.ME, 43, 257 } }))
    T.equal(t.actions[W.MOB].name, "Foot Kick")
    t:on_action(action(W.MOB, 7, 24931, { { W.ME, 43, 1 } }))
    T.equal(t.actions[W.MOB].name, "Combo")  -- a monster using a player's weapon skill
    t:on_action(action(W.ME, 3, 1, { { W.MOB, 185, 300 } }))
    T.equal(t.actions[W.ME].name, "Combo")
    t:on_action(action(W.ME, 6, 35, { { W.MOB, 100, 0 } }))
    T.equal(t.actions[W.ME].name, "Provoke")
    t:on_action(action(W.ME, 5, 4112, { { W.ME, 24, 50 } }))
    T.equal(t.actions[W.ME].name, "Potion")
    t:on_action(action(W.MOB, 11, 999, { { W.ME, 185, 10 } }))
    T.equal(t.actions[W.MOB].name, "Unknown (id:999)")
  end,

  ["melee, ranged attacks and empty starts are not actions"] = function()
    local t = setup()
    t:on_action(action(W.MOB, 1, 0, { { W.ME } }))
    t:on_action(action(W.MOB, 12, 24931, { { W.ME } }))
    t:on_action(action(W.MOB, 8, 24931, { { W.ME, 327, 0 } }))
    T.equal(t.actions, {})
  end,

  ["a spell that gives a monster an effect is remembered with where it stood"] = function()
    local t = setup()
    t:on_action(action(W.ME, 4, 253, { { W.MOB, 236, 2 } }))
    T.equal(t.debuffs[W.MOB][2], { target = W.MOB, spell = 253, effect = 2, time = 1000, pos = { x = 10, z = 0 } })
    T.equal(t:helpless(W.MOB), true)
  end,

  ["effects on players, and spells that did nothing, are not tracked"] = function()
    local t = setup()
    t:on_action(action(W.MOB, 4, 253, { { W.FRIEND, 236, 2 } }))
    t:on_action(action(W.ME, 4, 253, { { W.MOB, 75, 0 } }))
    t:on_action(action(W.ME, 4, 144, { { W.MOB, 2, 80 } }))
    T.equal(t.debuffs, {})
  end,

  ["a sleeping monster that acts has woken"] = function()
    local t = setup()
    t:on_action(action(W.ME, 4, 253, { { W.MOB, 236, 2 } }))
    t:on_action(action(W.MOB, 1, 0, { { W.ME } }))
    T.equal(t.debuffs[W.MOB], {})
  end,

  ["a bound monster may act, but not move"] = function()
    local t, w = setup()
    t:on_action(action(W.ME, 4, 258, { { W.MOB, 236, 11 } }))
    t:on_action(action(W.MOB, 1, 0, { { W.ME } }))
    T.equal(t.debuffs[W.MOB][11].effect, 11)
    w.entities[W.MOB].pos.x = 11
    t:on_action(action(W.MOB, 1, 0, { { W.ME } }))
    T.equal(t.debuffs[W.MOB], {})
  end,

  ["an effect wears off by its battle message"] = function()
    local t = setup()
    t:on_action(action(W.ME, 4, 253, { { W.MOB, 236, 2 } }))
    t:on_message(W.MOB, 100, 2)
    T.equal(t:helpless(W.MOB), true)
    t:on_message(W.MOB, 204, 2)
    T.equal(t:helpless(W.MOB), false)
    t:on_message(W.MOB2, 206, 2)
  end,

  ["actions go stale: 30 seconds under way, 3 once finished"] = function()
    local t, w = setup()
    t:on_action(action(W.MOB, 8, 24931, { { W.ME, 327, 144 } }))
    t:on_action(action(W.ME, 3, 1, { { W.MOB, 185, 300 } }))
    w.time = 1004
    t:clean()
    T.equal({ t.actions[W.MOB] ~= nil, t.actions[W.ME] ~= nil }, { true, false })
    w.time = 1031
    t:clean()
    T.equal(t.actions, {})
  end,

  ["enmity is dropped when the monster is dead, gone, idle or far"] = function()
    local t, w = setup()
    for _, mob in ipairs({ W.MOB, W.MOB2, W.MOB3 }) do
      t:on_action(action(mob, 1, 0, { { W.ME } }))
      w.entities[mob].heading = math.pi  -- facing us, to the west
    end
    w.time = 1002
    w.entities[W.MOB].hpp = 0
    t:clean()
    T.equal(t.enmity[W.MOB] ~= nil, true)  -- not looked at for 3 seconds
    w.time = 1004
    t:clean()
    T.equal({ t.enmity[W.MOB] ~= nil, t.enmity[W.MOB2] ~= nil, t.enmity[W.MOB3] ~= nil }, { false, true, true })
    w.entities[W.MOB2].status = 0
    w.entities[W.MOB3].pos.x = 60
    t:clean()
    T.equal(t.enmity, {})
    t:on_action(action(W.MOB, 1, 0, { { W.ME } }))
    w.entities[W.MOB] = nil
    w.time = 1010
    t:clean()
    T.equal(t.enmity, {})
  end,

  ["a monster that turns away has no known target, but keeps its enmity"] = function()
    local t, w = setup()
    t:on_action(action(W.MOB, 1, 0, { { W.ME } }))
    w.entities[W.MOB].heading = math.pi  -- we are to its west
    w.time = 1004
    t:clean()
    T.equal(t.enmity[W.MOB].pc, W.ME)
    w.entities[W.MOB].heading = math.pi / 2
    t:clean()
    T.equal(t.enmity[W.MOB], { mob = W.MOB, time = 1000 })
  end,

  ["facing follows the client's headings: east 0, south a quarter turn, clockwise"] = function()
    local function at(x, z, heading) return { pos = { x = x, z = z }, heading = heading } end
    local b = at(0, 0, 0)
    T.equal(Tracking.looking_at(at(-5, 0, 0), b), true)                -- east of it
    T.equal(Tracking.looking_at(at(0, 5, math.pi / 2), b), true)       -- south of it
    T.equal(Tracking.looking_at(at(5, 0, math.pi), b), true)           -- west
    T.equal(Tracking.looking_at(at(0, -5, 3 * math.pi / 2), b), true)  -- north
    T.equal(Tracking.looking_at(at(-5, 0, math.pi), b), false)         -- its back turned
    T.equal(Tracking.looking_at(at(-5, 0, 2 * math.pi - 0.1), b), true)  -- across the wrap
    T.equal(Tracking.looking_at(at(-5, 0, 0.2), b), false)
    T.equal(Tracking.looking_at(nil, b), false)
  end,

  ["effects are dropped with the monster"] = function()
    local t, w = setup()
    t:on_action(action(W.ME, 4, 253, { { W.MOB, 236, 2 }, { W.MOB2, 236, 2 } }))
    w.entities[W.MOB].hpp = 0
    w.entities[W.MOB2] = nil
    t:clean()
    T.equal(t.debuffs, {})
  end,

  ["the aggro list is lowest HP first, the helpless last"] = function()
    local t, w = setup()
    for _, mob in ipairs({ W.MOB, W.MOB2, W.MOB3 }) do t:on_action(action(mob, 1, 0, { { W.ME } })) end
    w.entities[W.MOB].hpp, w.entities[W.MOB2].hpp, w.entities[W.MOB3].hpp = 20, 80, 50
    local function names()
      local out = {}
      for i, mob in ipairs(t:ordered_aggro()) do out[i] = mob.name end
      return out
    end
    T.equal(names(), { "Mob", "Mob Three", "Mob Two" })
    t:on_action(action(W.ME, 4, 253, { { W.MOB, 236, 2 } }))
    T.equal(names(), { "Mob Three", "Mob Two", "Mob" })
    w.entities[W.MOB3] = nil
    T.equal(names(), { "Mob Two", "Mob" })
  end,

  ["a zone change forgets everything"] = function()
    local t = setup()
    t:on_action(action(W.MOB, 8, 24931, { { W.ME, 327, 144 } }))
    t:on_action(action(W.ME, 4, 253, { { W.MOB, 236, 2 } }))
    t:reset()
    T.equal({ t.actions, t.enmity, t.debuffs }, { {}, {}, {} })
  end,
}
