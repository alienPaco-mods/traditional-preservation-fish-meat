-- Checks raw meat and fish keeping by place (TraditionalPreservationFishMeatFrost.lua): loose pieces age nothing at or
-- below -2 C and on F.RAW_AGE_CURVE above it (a basement's cold slows them), never cooked; the sandbox off; a piece
-- kept by a station leaves its frost record behind. Run from the mod folder: luajit tests/test_frost.lua
local H = dofile((os.getenv("TPCORE") or "../TraditionalPreservationCore") .. "/tests/harness.lua")
local check, near = H.check, H.near
H.useModPaths()
H.installClock(0)
H.installModData()
H.installEvents()
ItemTag = { UNCUT_FISH = "uncut", FISH_MEAT = "fishmeat" }
dofile("42/media/lua/shared/TraditionalPreservationFishMeat.lua")
local F = TraditionalPreservationFishMeat
local Frost = require "TraditionalPreservationCore/Frost"

-- A raw piece that ages as vanilla's clock does: age advances by hand (ageBy), as the game would between looks.
local function piece(fullType, age)
    local self = { fullType = fullType, age = age or 1, modData = {} }
    function self:getFullType() return self.fullType end
    function self:getAge() return self.age end
    function self:setAge(x) self.age = x end
    function self:getModData() return self.modData end
    function self:isCooked() return self.cooked == true end
    function self:isBurnt() return false end
    return self
end
local function ageBy(item, hours) item.age = item.age + hours / 24 end

-- Test clocks start at the frost ledger's last hour, so every stretch is counted.
local hour = Frost.ledger().lastHour
local function weather(hours, celsius)
    for _ = 1, hours * 6 do
        hour = hour + 1 / 6
        Frost.recordWeather(hour, celsius)
    end
end

check("raw meat and fish freeze at -2 C", F.MEAT_FREEZE_C == -2 and F.MEAT_FROST.celsius == -2)
local kept = F.frostKeptTypes()
check("vanilla's raw fish and cuts, the Leg of Pork, TP's raw pieces and the soaked stages are kept",
    kept["Base.Walleye"] and kept["Base.FishFillet"] and kept["Base.Steak"] and kept["Base.Rabbitmeat"] and kept[F.LEG_OF_PORK]
    and kept[F.GUTTED_FISH] and kept[F.FISH_HALF] and kept[F.FISH_HEAD] and kept[F.FRESH_SAUSAGE] and kept[F.RAW_BLOOD_SAUSAGE]
    and kept[F.CASING_ITEM] and kept["TraditionalPreservationFishMeat.BeefSuet"] and kept[F.SOAKED_CHARQUE]
    and kept[F.SOAKED_SALT_FISH] and kept[F.SOAKED_COLD_FISH])
check("cured, dried and smoked stages are not", not kept[F.PRESSED_FISH] and not kept[F.SALT_DRIED] and not kept[F.CHARQUE]
    and not kept[F.HOT_MEAT] and not kept[F.DRY_CURED] and not kept[F.CURED_MEAT])

weather(1, 5)
local out, mild, cellar, off = piece("Base.Steak"), piece(F.GUTTED_FISH), piece("Base.Walleye"), piece("Base.Beef")
for _, item in ipairs({ out, mild }) do F.keepFrozen(item, hour, "Open") end
F.keepFrozen(cellar, hour, "Basement")
F.keepFrozen(off, hour, "Open")
check("the first look starts a frost record and changes nothing", out.modData[F.FROST_KEY] ~= nil and out.age == 1
    and F.frozenHours(out) == 0)

-- Ten hours outside at -5 C: the clock put 10 hours on each, frost takes them back off.
weather(10, -5)
for _, item in ipairs({ out, cellar, off }) do ageBy(item, 10) end
F.keepFrozen(out, hour, "Open")
F.keepFrozen(cellar, hour, "Basement")
SandboxVars = { TraditionalPreservationFishMeat = { FrostKeepsMeat = false } }
F.keepFrozen(off, hour, "Open")
SandboxVars = nil
check("ten hours at -5 C outside age a Steak nothing", near(out.age, 1) and near(F.frozenHours(out), 10, 1e-6))
local Weather = require "TraditionalPreservationCore/Weather"
local cellarRate = F.rawAgeRate(Weather.placeTemperature(Frost.ledger(), "Basement"))
check("a basement never freezes, but its cold keeps: the Walleye aged ten hours at the cellar's rate",
    cellarRate > 0 and cellarRate < 1 and near(cellar.age, 1 + 10 / 24 * cellarRate, 1e-4))
check("the curve: nothing frozen, a fridge's 0.2 at 4 C, vanilla's at 20 C and over", F.rawAgeRate(-5) == 0
    and F.rawAgeRate(-2) == 0 and near(F.rawAgeRate(4), 0.2) and near(F.rawAgeRate(12), 0.5) and F.rawAgeRate(25) == 1)
check("the sandbox off: vanilla's clock however cold, though the record kept up", near(off.age, 1 + 10 / 24)
    and near(F.frozenHours(off), 10, 1e-6))

-- Ten hours at +5 C: the cold's rate (F.rawAgeRate), the rest given back.
weather(10, 5)
ageBy(mild, 20)
ageBy(out, 10)
F.keepFrozen(out, hour, "Open")
check("ten hours at +5 C age it at the cold's rate", near(out.age, 1 + 10 / 24 * F.rawAgeRate(5), 1e-4)
    and near(F.frozenHours(out), 10 + 10 * (1 - F.rawAgeRate(5)), 1e-3))
F.keepFrozen(mild, hour, "Open")
check("a gutted fish out the whole twenty: the frozen ten given back, the cold ten in part",
    near(mild.age, 1 + 10 / 24 * F.rawAgeRate(5), 1e-4))

-- Never younger than at the last look (a stretch the clock didn't count, say in a powered freezer), never below 0.
weather(10, -5)
F.keepFrozen(out, hour, "Open")
check("frost never takes it younger than at the last look", near(out.age, 1 + 10 / 24 * F.rawAgeRate(5), 1e-4))
local young = piece("Base.Pork", 0.1)
F.giveFrostBack(young, 48, 0)
check("nor below 0", young.age == 0)
SandboxVars = { FoodRotSpeed = 1 }
local slow = piece("Base.Pork", 2)
F.giveFrostBack(slow, 24, 0)
SandboxVars = nil
check("at vanilla's pace: Food Spoilage Very Fast gives a day of frost back as 1.7 days", near(slow.age, 0.3))

local cooked = piece("Base.Steak")
cooked.cooked = true
check("cooked meat keeps on the curve too: a record", F.keepFrozen(cooked, hour, "Open") ~= nil
    and cooked.modData[F.FROST_KEY] ~= nil)
local burnt = piece("Base.Steak")
function burnt:isBurnt() return true end
check("burnt meat keeps vanilla's clock: no record", F.keepFrozen(burnt, hour, "Open") == nil)
check("vanilla's other meat, seafood and meat dishes are on the curve; salami and cans aren't",
    F.frostKeptTypes()["Base.MincedMeat"] and F.frostKeptTypes()["Base.Ham"] and F.frostKeptTypes()["Base.Shrimp"]
    and F.frostKeptTypes()["Base.FishFried"] and not F.frostKeptTypes()["Base.Salami"]
    and not F.frostKeptTypes()["Base.CannedChiliOpen"])
check("the cooked perishables are on the curve", F.frostKeptTypes()["TraditionalPreservationFishMeat.Cracklings"]
    and F.frostKeptTypes()["TraditionalPreservationFishMeat.BlackPudding"] and F.frostKeptTypes()[F.BLOOD_SAUSAGE]
    and F.frostKeptTypes()["TraditionalPreservationFishMeat.PottedMeatPortion"]
    and F.frostKeptTypes()["TraditionalPreservationFishMeat.PotOfSaltedMeat"] and F.frostKeptTypes()["TraditionalPreservationFishMeat.PotOfSuet"])
check("anything else is left alone", F.keepFrozen(piece("Base.Cabbage"), hour, "Open") == nil
    and F.keepFrozen(piece(F.CHARQUE), hour, "Open") == nil)

-- Vanilla ages a piece in a container only when the window draws it, after the look on the container being shown
-- (DaysForRottenFoodRemoval off): the look brings vanilla's clock up first, so the hours unseen come back.
local crated = piece("Base.Beef", 1.9)
local pending = 0
function crated:updateAge() self.age = self.age + pending / 24; pending = 0 end
F.keepFrozen(crated, hour, "Open")
weather(10, -9)
pending = 10
F.keepFrozen(crated, hour, "Open")
crated:updateAge()
check("a night in an outdoor crate at -9 C: vanilla's late hours given back, not added after the look", near(crated.age, 1.9, 1e-6))

-- A piece a station keeps: frost up to the hour it goes in, its record left behind.
local walleye = piece("Base.Walleye")
F.keepFrozen(walleye, hour, "Open")
weather(6, -5)
ageBy(walleye, 6)
walleye.modData.fishName = "Walleye"
function walleye:getActualWeight() return 1 end
function walleye:isCustomWeight() return false end
function walleye:getDisplayName() return "Walleye" end
function walleye:getModelIndex() return 6 end
function walleye:hasTag() return false end
for _, field in ipairs({ "Calories", "Proteins", "Lipids", "Carbohydrates", "BaseHunger", "HungChange" }) do
    walleye["get" .. field] = function() return 0 end
end
-- Where the game would find it: the open air.
local FluidAgeing = require "TraditionalPreservationCore/FluidAgeing"
local placeOfItem = FluidAgeing.placeOfItem
FluidAgeing.placeOfItem = function() return "Open" end
local hung = F.keptPiece(walleye, hour)
FluidAgeing.placeOfItem = placeOfItem
check("a piece going on a rack or in a tub: its frost counted to then, its record left behind",
    near(hung.age, 1) and hung.data[F.FROST_KEY] == nil and hung.data.fishName == "Walleye")

H.done()
