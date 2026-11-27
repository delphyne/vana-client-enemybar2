-- The words of //eb: the addon's handle_command, as far as it can be worked out without the client.
local M = {}

M.BARS = { "target", "subtarget", "focustarget", "aggro" }

local function set(list)
  local s = {}
  for _, v in ipairs(list) do s[v] = true end
  return s
end

local BAR_NAMES = set({ "target", "subtarget", "aggro", "focustarget", "all" })
local SHORT = { t = "target", st = "subtarget", a = "aggro", f = "focustarget", ft = "focustarget" }
local TRUE = set({ "true", "t", "yes", "y", "on" })
local FALSE = set({ "false", "f", "no", "n", "off" })

M.SET = set({ "set", "s" })
M.FOCUS = set({ "focustarget", "ft", "f" })
M.SETUP = set({ "demo", "setup", "debug", "test" })
M.HELP = set({ "help", "h", "man", "manual" })

-- What each setting of `//eb set` takes.
local KINDS = {
  pos = "pos", color = "colour", colour = "colour",
  font = "word", stack_dir = "word",
  font_size = "number", width = "number", count = "number", stack_padding = "number",
  show = "boolean", show_target_icon = "boolean", show_target = "boolean", show_debuff = "boolean",
  show_action = "boolean", show_dist = "boolean",
}
-- The settings that belong to the aggro stack alone, and the one every bar shares.
local AGGRO_ONLY = set({ "count", "stack_dir", "stack_padding" })
local SHARED = set({ "font" })
-- The words of the enum settings, as mod.toml spells them.
local WORDS = {
  stack_dir = { up = "Up", down = "Down" },
  font = { ui = "UI", game = "Game", regular = "Regular", bold = "Bold" },
}

-- A bar's name from what was typed (t, st, ft, a, all...), or nil.
function M.bar(name)
  name = name:lower()
  name = SHORT[name] or name
  return BAR_NAMES[name] and name or nil
end

-- true, false, or nil for a word that is neither.
function M.boolean(word)
  word = word:lower()
  if TRUE[word] then return true end
  if FALSE[word] then return false end
  return nil
end

-- The bars a name stands for.
function M.bars(bar)
  if bar == "all" then return M.BARS end
  return { bar }
end

-- `//eb set <setting> <bar> <value...>`: words is everything after "set".
-- Returns { setting, bar, value } or { error = "..." }. The value is {x, y} for pos, {r, g, b} for a colour, a
-- number, a boolean, or a word.
function M.set(words)
  if not (words[1] and words[2]) then
    return { error = "not enough arguments for \"set\"" }
  end
  local setting = words[1]:lower()
  local bar = M.bar(words[2])
  if not bar then
    return { error = "Unknown bar name: \"" .. words[2]:lower() .. "\"" }
  end
  local kind = KINDS[setting]
  if not kind then
    return { error = "Unknown setting: \"" .. setting .. "\"" }
  end
  local short = { error = "not enough arguments for \"" .. setting .. "\"" }
  local not_numeric = { error = "value is not numeric for \"" .. setting .. "\"" }
  local value
  if kind == "pos" then
    if not (words[3] and words[4]) then return short end
    local x, y = tonumber(words[3]), tonumber(words[4])
    if not (x and y) then return not_numeric end
    value = { x = x, y = y }
  elseif kind == "colour" then
    if not (words[3] and words[4] and words[5]) then return short end
    local r, g, b = tonumber(words[3]), tonumber(words[4]), tonumber(words[5])
    if not (r and g and b) then return not_numeric end
    value = { r, g, b }
    setting = "colour"
  elseif kind == "word" then
    if not words[3] then return short end
    value = WORDS[setting][words[3]:lower()]
    if not value then return { error = "unknown value for \"" .. setting .. "\"" } end
  elseif kind == "number" then
    if not words[3] then return short end
    value = tonumber(words[3])
    if not value then return not_numeric end
  else
    if not words[3] then return short end
    value = M.boolean(words[3])
    if value == nil then return { error = "unknown value for \"" .. setting .. "\"" } end
  end
  return { setting = setting, bar = bar, value = value }
end

local function literal(value)
  if type(value) == "table" then
    return ("[%d, %d, %d, 255]"):format(math.floor(value[1]), math.floor(value[2]), math.floor(value[3]))
  elseif type(value) == "number" then
    return ("%d"):format(math.floor(value))
  end
  return tostring(value)
end

-- The lines the player types to make a parsed `set` (not pos) happen: a mod cannot change its own settings.
function M.lua_set(mod_id, parsed)
  local keys = {}
  if SHARED[parsed.setting] then
    keys[1] = parsed.setting
  elseif AGGRO_ONLY[parsed.setting] then
    keys[1] = "aggro_" .. parsed.setting
  else
    for _, bar in ipairs(M.bars(parsed.bar)) do keys[#keys + 1] = bar .. "_" .. parsed.setting end
  end
  local lines = {}
  for _, key in ipairs(keys) do
    lines[#lines + 1] = ("/lua set %s %s %s"):format(mod_id, key, literal(parsed.value))
  end
  return lines
end

-- The entity a typed name means: an exact name, else the first whose name starts with it, else the first whose
-- name holds it. Any case.
function M.find_by_name(entities, name)
  name = name:lower()
  local starts, holds
  for _, e in ipairs(entities) do
    local n = (e.name or ""):lower()
    if n == name then
      return e
    elseif not starts and n:sub(1, #name) == name then
      starts = e
    elseif not holds and n:find(name, 1, true) then
      holds = e
    end
  end
  return starts or holds
end

return M
