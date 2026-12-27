local _, FLT = ...
local GV, api = FLT.GearValue, ForeverLevelingBiS_API
-- GetTotals was added in v6. Never combine a provider's gain with OneForAll's total.
if type(api) ~= "table" or (tonumber(api.version) or 0) < 6 or type(api.UPGRADE_GAIN) ~= "number" then return end
for _, fn in ipairs({ "GetGain", "ScoreItem", "GetTotals", "GetSpecLines", "OnChanged" }) do
  if type(api[fn]) ~= "function" then return end
end

local provider = { key = "flb", name = "Forever Leveling BiS" }
local total, lines
function provider.OnChanged(refresh)
  api.OnChanged(function()
    total, lines = nil, nil
    refresh()
  end)
end

-- Line 1 follows talent swaps. Never save a line number or use an OFA spec index here.
local function specLines()
  lines = lines or api.GetSpecLines()
  return lines or {}
end
function provider.Label()
  local main = specLines()[1]
  if not main then return provider.name end
  return "FLB " .. main.spec .. (main.compare == "set" and " (set)" or "")
end

function provider.Total()
  -- GetTotals also ranks the entire BiS list. Fetch it lazily, once per change.
  if total == nil then
    local totals = api.GetTotals()
    total = totals and totals.worn or false
  end
  return total or nil
end

local function item(id, link)
  if type(link) == "string" and tonumber(link:match("item:(%d+)")) == id then return link end
  return id
end

local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local carriedOptions = { carried = true }
local function equipped(id, link, loc)
  for _, slot in ipairs(FLT.GEAR_LOC_SLOTS[loc] or {}) do
    if GetInventoryItemID("player", slot) == id and (not link or GV.SameItem(link, GetInventoryItemLink("player", slot))) then
      return true
    end
  end
  return false
end
function provider.Upgrade(id, link)
  local ref = item(id, link)
  local loc = select(4, instant(id))
  local score, loading = api.ScoreItem(ref, loc == "INVTYPE_WEAPONOFFHAND")
  if loading or not score then return nil end
  local gain, pending = api.GetGain(ref)
  if pending then return score end
  if gain == nil then return nil end
  return score, gain, gain == 0 and equipped(id, link, loc)
end

function provider.PlannerGain(id, link)
  local gain, loading = api.GetGain(item(id, link))
  if loading then return nil, true end
  if not gain or gain < api.UPGRADE_GAIN then return false end
  return gain
end

function provider.Change(id, link, carried)
  local gain, loading = api.GetGain(item(id, link), nil, carried and carriedOptions or nil)
  if loading or gain == nil then return nil end
  if gain == 0 and equipped(id, link, select(4, instant(id))) then return "worn" end
  if math.abs(gain) < api.UPGRADE_GAIN then return "same" end
  local worn = provider.Total()
  if not worn then return nil end
  if worn <= 0 then return gain > 0 and "new" or nil end
  return gain > 0 and "up" or "down", math.abs(gain) / worn * 100
end

-- GetGain checks eligibility for each line but only gives one result. Score the
-- actual worn links separately so both rings or trinkets have their own baseline.
local function comparison(ref, slots, worn, opts, i, line)
  local gain, loading = api.GetGain(ref, i, opts)
  if loading or gain == nil then return end
  local score, pending = api.ScoreItem(ref, slots[1] == 17, i)
  if pending or not score then return end
  local row = { label = "FLB " .. (line.label or line.spec), score = score, worn = worn }
  if worn then return row end
  if slots[1] == 16 or slots[1] == 17 then
    -- A weapon swap can change both hands. Only FLB knows the pairing.
    row.gain = gain
    return row
  end
  row.wornOnly = line.compare ~= "worn"
  for _, slot in ipairs(slots) do
    local other = FLT.Str(GetInventoryItemLink("player", slot))
    if other then
      local base, waiting = api.ScoreItem(other, false, i)
      if base and not waiting then row[#row + 1] = { link = other, delta = score - base, base = base } end
    end
  end
  return row
end

function provider.Comparisons(id, link, carried)
  local loc = select(4, instant(id))
  local slots = FLT.GEAR_LOC_SLOTS[loc]
  if not slots then return end
  local ref, rows = item(id, link), {}
  local worn = equipped(id, link, loc)
  for i, line in ipairs(specLines()) do
    local row = comparison(ref, slots, worn, carried and carriedOptions or nil, i, line)
    if row then rows[#rows + 1] = row end
  end
  return rows
end

GV.AddProvider(provider)
