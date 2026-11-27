-- What a bar shows for an entity: the colour of its name, the icon of what holds it, and the made-up values of setup
-- mode. The addon's get_tint_by_target, check_claim and bars.update_status.
local M = {}

M.COLOURS = {
  dead = { 155, 155, 155 },
  ours = { 255, 255, 255 },      -- claimed by us or our party (the addon's was a pink, 255 130 130)
  alliance = { 255, 142, 205 },  -- claimed by the alliance's other parties
  ally = { 102, 255, 255 },      -- a party or alliance member, or one of their pets
  player = { 255, 255, 255 },
  npc = { 150, 225, 150 },       -- town NPCs and doors
  unclaimed = { 230, 230, 138 },
  other = { 153, 102, 255 },     -- claimed by somebody else
}

-- Who holds the claim: 1 us, 2 our party, 3 the alliance's other parties, 0 anyone else or nobody.
function M.claim(tracking, claim_id, me)
  if claim_id == me then return 1 end
  local party = claim_id ~= 0 and tracking:ally(claim_id)
  if party == 1 then return 2 end
  if party then return 3 end
  return 0
end

-- The colour of an entity's name. `me` is our server id.
function M.tint(tracking, target, me)
  local c = M.COLOURS
  if target.hpp == 0 then return c.dead end
  local claim = M.claim(tracking, target.claim or 0, me)
  if claim == 1 or claim == 2 then return c.ours end
  if claim == 3 then return c.alliance end
  if target.id ~= me and tracking:ally(target.id) then return c.ally end
  if target.kind == "player" then return c.player end
  if target.kind == "npc" then return c.npc end
  if (target.claim or 0) == 0 then return c.unclaimed end
  return c.other
end

-- The effects with an icon, in the order they are looked for.
local ICONS = {
  { "sleep", 2 }, { "sleep", 19 }, { "sleep", 193 },
  { "petrified", 7 },
  { "terror", 28 },
  { "bound", 11 },
}

-- The icon for a monster's tracked effects (tracking.debuffs[id]), or nil.
function M.status(debuffs)
  if not debuffs then return nil end
  for _, icon in ipairs(ICONS) do
    if debuffs[icon[2]] then return icon[1] end
  end
  return nil
end

function M.status_path(icon)
  return "img/icons/" .. icon .. ".png"
end

-- Setup mode: every bar filled in, so each option's effect shows.
local DEMO = {
  target = { name = "Target Name", hpp = 79, dist = 12.1, target_type = 1 },
  subtarget = { name = "Subtarget Name", hpp = 53, dist = 11.4, target_type = 2 },
  focustarget = { name = "Focus Target Name", hpp = 36, dist = 8.6, target_type = 1 },
  aggro = { name = "Aggro Target Name", hpp = 47, dist = 6.6, target_type = 1 },
}

function M.demo(bar)
  local d = DEMO[bar]
  return { name = d.name, hpp = d.hpp, dist = d.dist, target_type = d.target_type, action = "Action Name",
    enmity = { name = "Mob Target", colour = M.COLOURS.ally }, tint = M.COLOURS.ours }
end

return M
