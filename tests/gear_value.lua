-- Run from the repository root with lua5.1 tests/gear_value.lua.
local function eq(got, want)
  assert(got == want, "expected " .. tostring(want) .. ", got " .. tostring(got))
end

function wipe(t) for k in pairs(t) do t[k] = nil end end
function CreateFrame() return { RegisterEvent = function() end, SetScript = function() end } end
function UnitClass() return "Shaman", "SHAMAN" end
function UnitLevel() return 60 end
function GetInventoryItemID(_, slot) if slot == 1 then return 10 end end
function GetInventoryItemLink(_, slot) if slot == 1 then return "item:10" end end
function GetItemInfoInstant(id)
  if id == 11122 or id == 13 or id == 14 then return id, nil, nil, "INVTYPE_TRINKET", nil, 4, 0 end
  return id, nil, nil, "INVTYPE_HEAD", nil, 4, 3
end
function GetItemInfo(id) return "Test helm", "item:" .. id end
function GetItemStats(link) return { ITEM_MOD_STRENGTH_SHORT = tonumber(link:match("item:(%d+)")) } end

local db = {}
OneForAllCharDB = db
local FLT = {
  Who = {}, GEAR_LOC_SLOTS = { INVTYPE_HEAD = { 1 } }, GearCanUse = function() return true end,
  GEAR_STAT_KEYS = { ITEM_MOD_STRENGTH_SHORT = "str" }, GEAR_CUSTOM_STATS = { { "str" } },
  GEAR_WEIGHTS = { SHAMAN = { specs = { { name = "Enhancement", raid = { str = 2 } } } } },
  TalentPointsPerTree = function() return { 5, 0, 0 } end,
  QoL = { Get = function(key) return key == "gearValue" end },
  SafeCall = function(_, fn, ...) return fn(...) end,
}
local function loadUI(file) assert(loadfile("OneForAll/UI/" .. file .. ".lua"))("OneForAll", FLT) end
loadUI("GearValue")
loadUI("GearPawn")
local GV = FLT.GearValue

local function native()
  local score, gain = GV.Upgrade(12)
  eq(score, 24)
  eq(gain, 4)
  eq(GV.Total(), 20)
  local kind, pct = GV.Change(12)
  eq(kind, "up")
  eq(pct, 20)
  eq(GV.Change(10), "worn")
  eq(GV.Change(8), "down")
end
native()
GV.NewProfile("Test", { str = 4 })
eq(GV.Upgrade(12), 48)
eq(GV.DisplayName(), "Test")
GV.SetSpec(nil)
local name, weights = GV.PawnParse('( Pawn: v1: "Test": Strength=3 )')
eq(name, "Test")
eq(weights.str, 3)
PawnCommon = {}
function PawnIsReady() return true end
function PawnGetAllScalesEx() return { { Name = "Enhancement", IsVisible = true } } end
function PawnGetAllStatValues() return { Strength = 3 } end
GV.SetUsePawn(true)
eq(GV.Upgrade(12), 36)
eq(GV.FromPawn(), "Enhancement")
GV.SetUsePawn(false)
GV.SetSpec("pawn:Enhancement")
eq(GV.DisplayName(), "Enhancement")
eq(GV.Upgrade(12), 36)
GV.SetSpec(nil)
native()
eq(GV.PlannerGain(12), 4)
eq(GV.PlannerGain(8), false)

-- A saved preference survives an absent or incompatible optional dependency.
db.gearProvider = "flb"
loadUI("GearForeverLevelingBiS")
native()
ForeverLevelingBiS_API = { version = 5 }
loadUI("GearForeverLevelingBiS")
native()
ForeverLevelingBiS_API = { version = 9 }
loadUI("GearForeverLevelingBiS")
native()
db.gearProvider = nil

-- Any evaluator with the same contract can replace the native one.
GV.AddProvider({
  key = "test", name = "Test provider",
  Upgrade = function() return 7, 2 end,
  Change = function() return "up", 10 end,
  Total = function() return 20 end,
  PlannerGain = function() return 2 end,
})
GV.PickSpec("test")
eq(GV.DisplayName(), "Test provider")
eq(GV.Upgrade(12), 7)
eq(GV.PlannerGain(12), 2)
eq(select(2, GV.Change(12)), 10)
GV.PickSpec(0)
native()

local gain, loading, total, totalsRead = 5, false, 200, 0
local spec, changed, lastRef, carried, queued = "enhancement"
C_Timer = { After = function(_, fn) queued = fn end }
ForeverLevelingBiS_API = {
  version = 6, UPGRADE_GAIN = 0.25,
  GetSpecLines = function() return { { spec = spec, compare = "worn" } } end,
  ScoreItem = function(ref) lastRef = ref; return 75 end,
  GetGain = function(ref, line, opts)
    eq(line, nil)
    lastRef, carried = ref, opts and opts.carried
    return gain, loading
  end,
  GetTotals = function()
    totalsRead = totalsRead + 1
    if total then return { worn = total, best = 500 } end
  end,
  OnChanged = function(fn) changed = fn end,
}
loadUI("GearForeverLevelingBiS")
loadUI("GearMarks")
native()
local opts, pick = GV.SpecOptions()
local found
for _, entry in ipairs(opts) do if entry.key == "flb" then found = entry.label end end
eq(found, "Forever Leveling BiS")
eq(pick, 0)
GV.PickSpec("flb")
eq(db.gearProvider, "flb")
eq(GV.DisplayName(), "FLB enhancement")
eq(select(2, GV.SpecOptions()), "flb")
local link = "|Hitem:12::::::::::::1:1234|h[Test]|h"
local score, delta = GV.Upgrade(12, link)
eq(score, 75)
eq(delta, 5)
eq(lastRef, link)
local kind, pct = GV.Change(12, link)
eq(kind, "up")
eq(pct, 2.5)
eq(GV.PlannerGain(12, link), 5)
eq(GV.Total(), 200)
eq(GV.EnchantTotal(), 20)
eq(totalsRead, 1)
eq(FLT.GearMarks.IsUpgrade(12, true, link), true)
eq(carried, true)
eq(FLT.GearMarks.IsUpgrade(12, nil, link), true)
eq(carried, nil)
GV.Change(12, "item:99")
eq(lastRef, 12)
gain = 0.24
eq(GV.Change(12), "same")
eq(GV.PlannerGain(12), false)
gain = 0.25
eq(GV.Change(12), "up")
gain = -5
eq(GV.Change(12), "down")
gain = 0
eq(GV.Change(10), "worn")
eq(select(3, GV.Upgrade(10)), true)
eq(GV.Change(12), "same")
gain = nil
eq(GV.Change(12), nil)
eq(GV.Upgrade(12), nil)
eq(GV.PlannerGain(12), false)
loading = true
eq(GV.Change(12), nil)
local value, pending = GV.PlannerGain(12)
eq(value, nil)
eq(pending, true)
local gen = GV.gen
gain, loading, total, spec = 5, false, 100, "elemental"
changed()
assert(GV.gen > gen)
queued()
eq(GV.DisplayName(), "FLB elemental")
eq(select(2, GV.Change(12)), 5)
eq(totalsRead, 2)
total = nil
changed()
eq(GV.Change(12), nil)
total = 0
changed()
eq(GV.Change(12), "new")
total = 100
changed()

-- All comparisons inside WithSpec must use their own native weights.
eq(GV.WithSpec("s1", native), true)
eq(GV.WithSpec("s1", function() error("probe") end), false)
eq(GV.Total(), 100)
db.gearSets = { { name = "Test", specs = { s1 = true }, items = { [1] = "item:10" } } }
GV.SetBase("Test")
eq(GV.DisplayName(), "OFA Enhancement")
native()
GV.SetBase(nil)
eq(GV.Total(), 100)
FLT.Who.key = "alt"
GV.Retarget()
native()
for _, entry in ipairs(GV.SpecOptions()) do assert(entry.key ~= "flb") end
FLT.Who.key = nil
GV.Retarget()
eq(GV.Total(), 100)
GV.PickSpec(0)
eq(db.gearProvider, nil)
native()
gen = GV.gen
changed()
eq(GV.gen, gen)
-- Carrot on a Stick versus both equipped trinkets. The FLB tooltip itself is absent.
local function tooltip(id, ref)
  local rows = {}
  local function add(_, left, right)
    rows[#rows + 1] = left .. (type(right) == "string" and (" " .. right) or "")
  end
  GV.TooltipLine({ AddLine = add, AddDoubleLine = add }, id, ref)
  return table.concat(rows, "\n")
end
db.gearSets = nil
GV._reset()
assert(tooltip(12, link):find("+20%", 1, true))
local wornID, wornLink = GetInventoryItemID, GetInventoryItemLink
FLT.GEAR_LOC_SLOTS.INVTYPE_TRINKET = { 13, 14 }
local links = { [13] = "|Hitem:13|h[Icon]|h", [14] = "|Hitem:14|h[Medallion]|h" }
function GetInventoryItemLink(_, slot) return links[slot] end
function GetInventoryItemID(_, slot) return links[slot] and slot end
local lines = { { label = "Verstärkung", spec = "enhancement", compare = "worn" },
                { label = "Wiederherstellung", spec = "restoration", compare = "bags" } }
local scores = { { [13] = 37.9, [14] = 31 }, { [13] = 12, [14] = 0 } }
local api, candidate = ForeverLevelingBiS_API, 0
api.GetSpecLines = function() return lines end
api.GetGain = function(ref, line) return line == 2 and 0 or -31, loading end
api.ScoreItem = function(ref, offHand, line)
  local id = tonumber(ref:match("item:(%d+)"))
  if id == 11122 then return candidate end
  return scores[line][id], scores[line][id] == nil
end
total = 1476
GV.PickSpec("flb")
changed()
local function carrot() return tooltip(11122, "item:11122") end
local shown = carrot()
assert(shown:find("Icon %-37%.9 %(%-100%%%)") and shown:find("Medallion %-31%.0 %(%-100%%%)"), shown)
assert(shown:find("Verstärkung") and shown:find("Wiederherstellung") and shown:find("Icon %-12%.0 %(%-100%%%)"), shown)
assert(not shown:find("2.1%", 1, true) and not shown:find("inf") and not shown:find("nan"))
assert(shown:find("Medallion 0.0", 1, true) and not shown:find("Medallion 0.0 (", 1, true))
local equipped = tooltip(13, links[13])
assert(equipped:find("Equipped  37.9", 1, true) and not equipped:find("Medallion"))
candidate = 46.5
assert(carrot():find("Medallion +15.5 (+50%)", 1, true))
candidate = 0
loading = true
eq(carrot(), "")
loading = false
scores[1][13] = nil
assert(not carrot():find("37.9", 1, true))
lines = { lines[1] }
changed()
assert(not carrot():find("Wiederherstellung"))
GV.PickSpec(0)
GetInventoryItemID, GetInventoryItemLink = wornID, wornLink
print("Gear Value tests passed")
