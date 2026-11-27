-- A small zone for the tests: us, a party member with a pet, an alliance member, a stranger, a trust, monsters and an
-- NPC, as the client's Entity tables. world.lua's `new` gives a fresh copy and the `world` table lib/tracking takes.
local M = {}

M.ME = 0x00100001
M.FRIEND = 0x00100002    -- in our party
M.ALLY = 0x00100003      -- in the alliance's second party
M.STRANGER = 0x00100004
M.PET = 0x01064701       -- the friend's pet
M.TRUST = 0x01064702     -- our trust
M.MOB = 0x01064010
M.MOB2 = 0x01064011
M.MOB3 = 0x01064012
M.NPC = 0x01064020

local function entity(id, index, name, kind, x, z, extra)
  local e = { id = id, index = index, name = name, kind = kind, pos = { x = x, y = 0, z = z }, heading = 0, hpp = 100,
    status = 1, claim = 0, master = 0, trust = false }
  for k, v in pairs(extra or {}) do e[k] = v end
  return e
end

function M.new()
  local w = { time = 1000 }
  w.entities = {
    [M.ME] = entity(M.ME, 0x401, "Me", "player", 0, 0, { status = 0 }),
    [M.FRIEND] = entity(M.FRIEND, 0x402, "Friend", "player", 2, 0, { status = 0 }),
    [M.ALLY] = entity(M.ALLY, 0x403, "Ally", "player", 4, 0, { status = 0 }),
    [M.STRANGER] = entity(M.STRANGER, 0x404, "Stranger", "player", 6, 0, { status = 0 }),
    [M.PET] = entity(M.PET, 0x701, "Pet", "mob", 2, 2, { master = 0x402 }),
    [M.TRUST] = entity(M.TRUST, 0x702, "Trust", "mob", 0, 2, { master = 0x401, trust = true }),
    [M.MOB] = entity(M.MOB, 0x010, "Mob", "mob", 10, 0),
    [M.MOB2] = entity(M.MOB2, 0x011, "Mob Two", "mob", 12, 0),
    [M.MOB3] = entity(M.MOB3, 0x012, "Mob Three", "mob", 14, 0),
    [M.NPC] = entity(M.NPC, 0x020, "Shopkeeper", "npc", 3, 3, { status = 0 }),
  }
  w.members = { [M.ME] = 1, [M.FRIEND] = 1, [M.ALLY] = 2 }
  function w.entity(key)
    if w.entities[key] then return w.entities[key] end
    for _, e in pairs(w.entities) do
      if e.index == key then return e end
    end
    return nil
  end
  w.world = {
    now = function() return w.time end,
    entity = w.entity,
    me = function() return M.ME end,
    members = function() return w.members end,
    names = {
      spell = function(id) return ({ [253] = "Sleep", [144] = "Fire" })[id] end,
      item = function(id) return ({ [4112] = "Potion" })[id] end,
      ability = function(id) return ({ [1] = "Combo", [0x200 + 35] = "Provoke" })[id] end,
      mob_skill = function(id) return ({ [257] = "Foot Kick" })[id] end,
    },
  }
  return w
end

-- An action with one result per target: targets is a list of { id, message, value }.
function M.action(actor, category, param, targets)
  local a = { actor = actor, category = category, param = param, targets = {} }
  for i, t in ipairs(targets) do
    a.targets[i] = { id = t[1], results = { { message = t[2] or 1, value = t[3] or 0 } } }
  end
  return a
end

return M
