-- What the monsters around us are doing, worked out from the actions the server sends: the addon's
-- actionTracking.lua. Three tables, each keyed by a server id:
--
--   actions[actor]  the spell, weapon skill, ability or item an actor started or just finished
--   enmity[mob]     the monsters that have traded actions with our party or alliance, and who each last acted on
--   debuffs[mob]    the status effects our spells put on a monster, by effect id
--
-- Nothing here touches the client: `world` supplies what it needs to know.
--
--   world.now()        seconds, as os.time
--   world.entity(key)  an entity by server id or index (the client's Entity table), or nil when it is not here
--   world.me()         our server id
--   world.members()    { [server id] = 1, 2 or 3 }: our party (1) and the alliance's other parties
--   world.names        { spell = fn(id), item = fn(id), ability = fn(id), mob_skill = fn(id) }, each a name or nil
local M = {}

local function set(list)
  local s = {}
  for _, v in ipairs(list) do s[v] = true end
  return s
end

-- The server's action categories.
local TRACKED = set({ 3, 4, 5, 6, 7, 8, 9, 11 })
local STARTING = set({ 7, 8, 9 })
local COMPLETED = set({ 3, 4, 5, 6, 11 })
local SPELL = set({ 4, 8 })
local ITEM = set({ 5, 9 })
local WEAPON_SKILL = set({ 3, 7, 11 })
local JOB_ABILITY = 6
local SPELL_FINISHED = 4
-- The `param` of a start that is really an interruption.
local INTERRUPTED = 28787
-- A job ability's id in the client's ability table (res.ability): weapon skills come first there.
local JOB_ABILITY_BASE = 0x200

-- Battle messages: an effect wearing off, and a spell that gave its target an effect (the result's value is the
-- effect).
local WEARS_OFF = set({ 204, 206 })
local GAINS_EFFECT = set({ 236, 237, 268, 270, 271 })

-- The effects that stop a monster acting: it sorts last in the aggro list, and acting again means the effect is gone.
M.HELPLESS = set({ 2, 7, 19, 28, 193 })

-- Seconds an action stays: one still under way, and one that finished.
local ACTION_SECONDS, DONE_SECONDS = 30, 3
-- Seconds before an enmity entry is checked against the monster itself.
local ENMITY_SECONDS = 3
-- Yalms beyond which a monster is forgotten.
local FAR = 50
-- How far a monster may move with an effect that holds it in place.
local MOVED = 0.5
-- Radians a monster may face away from the one it is taken to be after.
local FACING = 0.15

function M.new(world)
  local self = { world = world, actions = {}, enmity = {}, debuffs = {} }
  return setmetatable(self, { __index = M })
end

function M:reset()
  self.actions, self.enmity, self.debuffs = {}, {}, {}
end

-- Which of our parties `id` is in (1 ours, 2 and 3 the alliance's others), counting a member's pet or trust with its
-- master; nil for anyone else.
function M:ally(id)
  local world = self.world
  if id == world.me() then return 1 end
  local members = world.members()
  if members[id] then return members[id] end
  local e = world.entity(id)
  if not e or (e.master or 0) == 0 then return nil end
  local master = world.entity(e.master)
  if not master then return nil end
  if master.id == world.me() then return 1 end
  return members[master.id]
end

-- true for a monster or NPC that acts by itself; false for a player, a player's pet or a trust; nil when it is not
-- here.
function M:is_npc(id)
  local e = self.world.entity(id)
  if not e then return nil end
  if e.kind == "player" or e.trust then return false end
  if (e.master or 0) ~= 0 then
    local master = self.world.entity(e.master)
    if master and master.kind == "player" then return false end
  end
  return true
end

-- Whether `a` faces `b`. Headings run clockwise from east and the ground is x (east) and z (north).
function M.looking_at(a, b)
  if not a or not b then return false end
  local want = math.atan(-(b.pos.z - a.pos.z), b.pos.x - a.pos.x)
  local off = (a.heading - want) % (2 * math.pi)
  if off > math.pi then off = 2 * math.pi - off end
  return off < FACING
end

-- The distance over the ground, as the addon measured it.
function M.distance(a, b)
  local dx, dz = a.pos.x - b.pos.x, a.pos.z - b.pos.z
  return math.sqrt(dx * dx + dz * dz)
end

local function first_result(a)
  local t = a.targets and a.targets[1]
  return t, t and t.results and t.results[1]
end

function M:track_enmity(a)
  for _, t in ipairs(a.targets or {}) do
    local pc, mob
    if self:ally(a.actor) then
      pc = a.actor
    elseif self:is_npc(a.actor) then
      mob = a.actor
    end
    if self:ally(t.id) then
      pc = t.id
    elseif self:is_npc(t.id) then
      mob = t.id
    end
    -- A monster and one of ours. When the monster acted, it is after whoever it acted on. When one of ours acted
    -- on a monster nobody was tracking, it is after them now.
    if pc and mob and (a.actor == mob or not self.enmity[mob]) then
      self.enmity[mob] = { pc = pc, mob = mob, time = self.world.now() }
      -- A monster's first target is the one it chose.
      if a.actor == mob then return end
    end
  end
end

function M:action_name(a, id)
  local names = self.world.names
  local name
  if SPELL[a.category] then
    name = names.spell(id)
  elseif ITEM[a.category] then
    name = names.item(id)
  elseif self:is_npc(a.actor) then
    -- A monster's own moves start at 256; below that it is using a player's weapon skill.
    name = names.mob_skill(id) or names.ability(id)
  elseif a.category == JOB_ABILITY then
    name = names.ability(JOB_ABILITY_BASE + id)
  elseif WEAPON_SKILL[a.category] then
    name = names.ability(id)
  end
  return name or ("Unknown (id:" .. id .. ")")
end

function M:track_actions(a)
  if not TRACKED[a.category] then return end
  local target, result = first_result(a)
  if not target or not result then return end
  if STARTING[a.category] and a.param == INTERRUPTED then
    self.actions[a.actor] = nil
    return
  end
  -- A start carries what is starting in its first result.
  local id = STARTING[a.category] and result.value or a.param
  if not id or id == 0 then return end
  if result.message == 0 and target.id == a.actor then
    -- The cast was interrupted.
    self.actions[a.actor] = nil
  else
    self.actions[a.actor] = { actor = a.actor, target = target.id, name = self:action_name(a, id),
      complete = COMPLETED[a.category] or false, time = self.world.now() }
  end
end

-- A monster that acts is no longer asleep, petrified or terrorised, and one that has moved is no longer held.
function M:check_conflicting_debuffs(a)
  local debuffs = self.debuffs[a.actor]
  if not debuffs or not self:is_npc(a.actor) then return end
  local actor = self.world.entity(a.actor)
  for effect, debuff in pairs(debuffs) do
    if M.HELPLESS[effect] then
      debuffs[effect] = nil
    elseif math.abs(debuff.pos.x - actor.pos.x) > MOVED or math.abs(debuff.pos.z - actor.pos.z) > MOVED then
      debuffs[effect] = nil
    end
  end
end

function M:track_debuffs(a)
  self:check_conflicting_debuffs(a)
  if a.category ~= SPELL_FINISHED then return end
  for _, t in ipairs(a.targets or {}) do
    local result = t.results and t.results[1]
    if result and GAINS_EFFECT[result.message] and self:is_npc(t.id) then
      local target = self.world.entity(t.id)
      self.debuffs[t.id] = self.debuffs[t.id] or {}
      self.debuffs[t.id][result.value] = { target = t.id, spell = a.param, effect = result.value,
        time = self.world.now(), pos = { x = target.pos.x, z = target.pos.z } }
    end
  end
end

-- An action from the server (the client's Action table).
function M:on_action(a)
  self:track_enmity(a)
  self:track_actions(a)
  self:track_debuffs(a)
end

-- A battle message that came by itself: an effect wearing off.
function M:on_message(target, message, param)
  if WEARS_OFF[message] and self.debuffs[target] then
    self.debuffs[target][param] = nil
  end
end

-- Drops what has gone stale. Run about once a second.
function M:clean()
  local world = self.world
  local now = world.now()
  for id, action in pairs(self.actions) do
    if now - action.time > (action.complete and DONE_SECONDS or ACTION_SECONDS) then
      self.actions[id] = nil
    end
  end
  local me = world.entity(world.me())
  for id, enmity in pairs(self.enmity) do
    if now - enmity.time > ENMITY_SECONDS then
      local mob = world.entity(enmity.mob)
      if not mob or mob.hpp == 0 or mob.status == 0 then
        -- Gone, dead, or idle again.
        self.enmity[id] = nil
      elseif enmity.pc and not M.looking_at(mob, world.entity(enmity.pc)) then
        enmity.pc = nil
      elseif me and M.distance(me, mob) > FAR then
        self.enmity[id] = nil
      end
    end
  end
  for id in pairs(self.debuffs) do
    local mob = world.entity(id)
    if not mob or mob.hpp == 0 then self.debuffs[id] = nil end
  end
end

function M:helpless(id)
  for effect in pairs(self.debuffs[id] or {}) do
    if M.HELPLESS[effect] then return true end
  end
  return false
end

-- The monsters with enmity that are here, as their entities: lowest HP first, with the helpless ones after the rest.
function M:ordered_aggro()
  local active, helpless = {}, {}
  for id in pairs(self.enmity) do
    local mob = self.world.entity(id)
    if mob then
      table.insert(self:helpless(id) and helpless or active, mob)
    end
  end
  local function by_hpp(a, b)
    if a.hpp ~= b.hpp then return a.hpp < b.hpp end
    return a.id < b.id
  end
  table.sort(active, by_hpp)
  table.sort(helpless, by_hpp)
  for _, mob in ipairs(helpless) do active[#active + 1] = mob end
  return active
end

return M
