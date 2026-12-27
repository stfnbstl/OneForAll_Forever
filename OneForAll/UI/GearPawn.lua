local _, FLT = ...
local GV, L = FLT.GearValue, FLT.L or setmetatable({}, { __index = function(_, k) return k end })
local function CDB() if FLT.Who and FLT.Who.DB then return FLT.Who.DB() end return OneForAllCharDB end

-- Pawn scale tags (user 29.11.: "Waere auch eine pawn Schnittstelle moeglich um Werte von pawn zu importieren?"): the text a player
-- copies out of Pawn, ( Pawn: v1: "Name": Strength=1.2, HitRating=10, ... ). Nothing of Pawn is used - only the text the player
-- pastes is read (Pawn itself is CC BY-NC-ND, CLAUDE.md). Hit, crit, dodge ... as 1 % values, as in our weights.
local PAWN_OUT = { str = "Strength", agi = "Agility", sta = "Stamina", int = "Intellect", spi = "Spirit", ap = "Ap", rap = "Rap",
  fap = "FeralAp", dpsmelee = "MainHandDps", dpsoh = "OffHandDps", speed = "MainHandSpeed", speedoh = "OffHandSpeed", dps = "RangedDps",
  wskill = "WeaponSkill", hit = "HitRating", crit = "CritRating", haste = "HasteRating", exp = "ExpertiseRating", spen = "SpellPenetration",
  sp = "SpellPower", heal = "Healing", mp5 = "Mp5", armor = "Armor", def = "DefenseRating", dodge = "DodgeRating", parry = "ParryRating",
  block = "BlockRating", bv = "BlockValue", fire = "FireSpellDamage", frost = "FrostSpellDamage", shadow = "ShadowSpellDamage",
  arcane = "ArcaneSpellDamage", nature = "NatureSpellDamage", holy = "HolySpellDamage", hp = "Health", hp5 = "Hp5", mana = "Mana" }
local PAWN_IN = { hit = "hit", crit = "crit", haste = "haste", expertise = "exp", spellhitrating = "hit", spellcritrating = "crit",
  spellhasterating = "haste", spelldamage = "sp", healingpower = "heal", attackpower = "ap", rangedattackpower = "rap", rangedap = "rap",
  feralattackpower = "fap", dps = "*dps", meleedps = "dpsmelee", meleespeed = "speed", speed = "speed", defense = "def", dodge = "dodge",
  parry = "parry", block = "block", hp = "hp", spellpen = "spen", manaregen = "mp5", firespellpower = "fire", frostspellpower = "frost",
  shadowspellpower = "shadow", arcanespellpower = "arcane", naturespellpower = "nature", holyspellpower = "holy" }
for k, v in pairs(PAWN_OUT) do PAWN_IN[v:lower()] = k end
PAWN_IN.onehanddps, PAWN_IN.twohanddps, PAWN_IN.meleespeed = "dpsmelee", "dpsmelee", "speed"
-- Pawn's stat names and values -> our weights (the higher where two names mean one stat); unknown names listed
local function fromPawn(values, w, unknown)
  local n = 0
  for k, v in pairs(values) do
    local key, val = type(k) == "string" and PAWN_IN[k:lower()], tonumber(v)
    if key and val then
      n = n + 1
      if key == "*dps" then w.dpsmelee = w.dpsmelee or val; w.dps = w.dps or val
      else w[key] = math.max(w[key] or val, val) end
    elseif unknown and val then unknown[#unknown + 1] = k end
  end
  for k, v in pairs(w) do if v == 0 then w[k] = nil end end
  return n
end

-- the live link to Pawn (6.5.0-beta22, user 29.11.: "bitte die pawn anbindung machen"): Pawn's public API ("Pawn API" in its Pawn.lua) -
-- PawnIsReady, PawnGetAllScalesEx, PawnGetAllStatValues - only when the player has Pawn; nothing of Pawn is shipped. Picks are
-- "pawn:<scale>" (gearSpec, gvOther). Every change in Pawn ends in PawnResetTooltips: then our weights are built again.
local pawnHooked, pawnRetry
local function pawnReady() return type(PawnIsReady) == "function" and PawnIsReady() and type(PawnGetAllStatValues) == "function" end
local function onPawnChange()
  local db = type(CDB()) == "table" and CDB()
  local inUse = db and (db.gearUsePawn or (type(db.gearSpec) == "string" and db.gearSpec:sub(1, 5) == "pawn:"))
  if not inUse and db and type(db.gvOther) == "table" then for k in pairs(db.gvOther) do if k:sub(1, 5) == "pawn:" then inUse = true end end end
  if inUse then GV.WeightsChanged() end
end
GV._pawnChanged = onPawnChange -- (tests)
local function hookPawn()
  if pawnHooked or type(PawnResetTooltips) ~= "function" then return end
  pawnHooked = true
  hooksecurefunc("PawnResetTooltips", onPawnChange)
end
local function pawnWeights(name)
  hookPawn()
  if not pawnReady() then
    -- Pawn still loading: once more in a few seconds
    if type(PawnIsReady) == "function" and not pawnRetry and C_Timer and C_Timer.After then
      pawnRetry = true; C_Timer.After(5, function() pawnRetry = nil; onPawnChange() end)
    end
    return nil
  end
  -- (Pawn writes an error into the chat for a scale it does not have)
  if type(PawnDoesScaleExist) == "function" and not PawnDoesScaleExist(name) then return nil end
  local ok, vals = pcall(PawnGetAllStatValues, name)
  if not ok or type(vals) ~= "table" then return nil end
  local w = {}
  if fromPawn(vals, w) == 0 then return nil end
  w.dpsmelee, w.dpsoh = w.dpsmelee or 0, w.dpsoh or 0
  return w
end
-- Pawn's scale for one of our specs: the same name without the class ("Hunter: Beast Mastery" = "Beast Mastery"), English or
-- translated; a scale shown in Pawn wins over a hidden one
local function pawnScaleFor(spec)
  if not pawnReady() then pawnWeights(""); return nil end -- (pawnWeights: once more later)
  if type(PawnGetAllScalesEx) ~= "function" then return nil end
  local ok, list = pcall(PawnGetAllScalesEx)
  if not ok or type(list) ~= "table" then return nil end
  local a, b, hidden = spec:lower(), (L[spec] or spec):lower(), nil
  for _, sc in ipairs(list) do
    local n = (GV.NoClass(sc.LocalizedName or sc.Name or "") or ""):lower()
    if sc.Name and (n == a or n == b) then
      if sc.IsVisible then return sc.Name end
      hidden = hidden or sc.Name
    end
  end
  return hidden
end
function GV.UsePawn() return type(CDB()) == "table" and CDB().gearUsePawn and true or false end
function GV.SetUsePawn(v)
  if type(CDB()) ~= "table" then return end
  CDB().gearUsePawn = v and true or nil
  GV.WeightsChanged()
  if FLT.GearMarks and FLT.GearMarks.Refresh then FLT.GearMarks.Refresh() end
end
-- Pawn is there at all (the switch is only shown then)
function GV.HasPawn() return type(PawnCommon) == "table" and type(PawnGetAllStatValues) == "function" and type(PawnIsReady) == "function" end
-- the Pawn scale the weights in use come from, or nil
function GV.FromPawn() return GV.WeightScale() end

-- the Pawn scales shown for this character: { key = "pawn:<name>", name = <shown name> }
function GV.PawnScales()
  local out = {}
  hookPawn()
  if not (pawnReady() and type(PawnGetAllScalesEx) == "function") then return out end
  local ok, list = pcall(PawnGetAllScalesEx)
  if not ok or type(list) ~= "table" then return out end
  for _, sc in ipairs(list) do
    if sc.IsVisible and sc.Name then out[#out + 1] = { key = "pawn:" .. sc.Name, name = GV.NoClass(sc.LocalizedName or sc.Name) } end
  end
  return out
end
local function pawnName(scale)
  if type(PawnGetScaleLocalizedName) == "function" then local ok, n = pcall(PawnGetScaleLocalizedName, scale); if ok and n then return n end end
  return scale
end

-- returns name, weights, unknown stat names - or nil and an error text
function GV.PawnParse(text)
  if type(text) ~= "string" then return nil, L["No Pawn scale found. Copy it in Pawn with \"Export\" and paste it here."] end
  local name, body = text:match('%(%s*Pawn%s*:%s*v%d+%s*:%s*"([^"]*)"%s*:%s*(.-)%s*%)')
  if not body then return nil, L["No Pawn scale found. Copy it in Pawn with \"Export\" and paste it here."] end
  local vals = {}
  for k, v in body:gmatch("([%a_][%w_]*)%s*=%s*(-?[%d%.]+)") do vals[k] = v end
  local w, unknown = {}, {}
  if fromPawn(vals, w, unknown) == 0 then return nil, L["No Pawn scale found. Copy it in Pawn with \"Export\" and paste it here."] end
  table.sort(unknown)
  return (name ~= "" and name or nil), w, unknown
end
function GV.PawnExport()
  local c, out = GV.CustomWeights(), {}
  for _, st in ipairs(FLT.GEAR_CUSTOM_STATS or {}) do
    local v, key = tonumber(c[st[1]]), PAWN_OUT[st[1]]
    if v and v ~= 0 and key then out[#out + 1] = key .. "=" .. (string.format("%.3f", v):gsub("0+$", ""):gsub("%.$", "")) end
  end
  return string.format('( Pawn: v1: "%s": %s )', (GV.ProfileName():gsub('"', "'")), table.concat(out, ", "))
end

-- A selected scale overrides the spec. Automatic matching only overrides built-in weights.
GV.WeightSource = {
  name = "Pawn",
  title = "Use Pawn",
  description = "Your specs take the weights of Pawn's scale with the same name (e.g. \"Hunter: Beast Mastery\") - here, in tooltips, bags and loot rolls. A change in Pawn counts at once. A spec without such a scale keeps OneForAll's weights.",
  Available = GV.HasPawn,
  Enabled = GV.UsePawn,
  SetEnabled = GV.SetUsePawn,
  Matches = function(key) return type(key) == "string" and key:sub(1, 5) == "pawn:" end,
  Weights = function(key) return pawnWeights(key:sub(6)) end,
  Label = function(key) return GV.NoClass(pawnName(key:sub(6))) end,
  Scales = GV.PawnScales,
  ForSpec = function(spec)
    if not GV.UsePawn() then return end
    local scale = pawnScaleFor(spec)
    if scale then return pawnWeights(scale), scale end
  end,
}
