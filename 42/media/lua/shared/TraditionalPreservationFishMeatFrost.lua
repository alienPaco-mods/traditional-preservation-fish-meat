-- Traditional Preservation (Fish & Meat): raw meat and fish keep by place (0.4.127; the natural freezer before). Vanilla's
-- raw food ages a day a day wherever it is but a powered fridge (0.2 by default) or freezer; here a cold place slows it
-- as it does real meat, on RAW_AGE_CURVE by Core's place temperature: vanilla's pace at 20 C, a fridge's at 4 C (a
-- cold cellar keeps as a fridge does), nothing at MEAT_FREEZE_C and below. Each look brings a raw piece's record (TP
-- Core's Frost ledger, a rate kind: the share of each hour the place takes off its ageing) up to now, at the place it
-- was seen in last, and gives that back. A powered fridge or freezer keeps vanilla's own rules. Only loose pieces:
-- carried, in a container or on the floor. A piece hung on a rack or packed in a tub is on the station's own record (F.keptPiece leaves its
-- frost record behind). Required by TraditionalPreservationFishMeat.lua.
require "TraditionalPreservationFishMeat/Common"
TraditionalPreservationFishMeat = TraditionalPreservationFishMeat or {}
local F = TraditionalPreservationFishMeat
local Frost = require "TraditionalPreservationCore/Frost"
local FluidAgeing = require "TraditionalPreservationCore/FluidAgeing"
local Weather = require "TraditionalPreservationCore/Weather"

-- Raw meat and fish freeze at -2 C (the salts and sugars in the flesh keep it from freezing at 0). Dry curing stops
-- there too (F.dryCureRate): frozen meat takes no salt.
F.MEAT_FREEZE_C = -2
F.MEAT_FROST = Frost.point(F.MEAT_FREEZE_C)
-- Days of age a day for raw meat and fish by the place's temperature (user, 2026-12-11): a steak's 2 fresh days keep 4
-- at 12 C, 10 at 4 C, about 13 at 0 C, as real meat keeps about five times longer cold than warm.
F.RAW_AGE_CURVE = { { F.MEAT_FREEZE_C, 0 }, { 0, 0.15 }, { 4, 0.2 }, { 8, 0.35 }, { 12, 0.5 }, { 16, 0.75 }, { 20, 1 } }
function F.rawAgeRate(celsius)
    return Weather.curve(F.RAW_AGE_CURVE, celsius)
end
-- The ledger's kind: the share of each hour a place takes off raw food's ageing (its process a save key).
F.RAW_KEEP = Frost.rateKind("rawKeepFM", function(celsius) return 1 - F.rawAgeRate(celsius) end)
F.FROST_KEY = "tpfmFrost"     -- a raw piece's frost record in its modData; never rename once the mod is out

-- TP's own raw pieces: from Gut Fish, Split Fish, butchering, the sausage and blood recipes, and the soaked stages,
-- which are raw again and must be cooked.
F.FROST_RAW = { F.GUTTED_FISH, F.FISH_HALF, F.FISH_HEAD, F.FRESH_SAUSAGE, F.RAW_BLOOD_SAUSAGE, F.CASING_ITEM,
    "TraditionalPreservationFishMeat.PorkFat", "TraditionalPreservationFishMeat.MuttonFat",
    "TraditionalPreservationFishMeat.BeefSuet", F.SOAKED_CHARQUE, F.SOAKED_SALT_FISH, F.SOAKED_COLD_FISH,
    -- Cooked perishables keep on the same curve (user, 2026-12-20: Cracklings aged at full speed in the frost).
    "TraditionalPreservationFishMeat.Cracklings", "TraditionalPreservationFishMeat.BlackPudding",
    "TraditionalPreservationFishMeat.BlackPuddingSlice", F.BLOOD_SAUSAGE, "TraditionalPreservationFishMeat.BloodSausageSlice",
    "TraditionalPreservationFishMeat.PottedMeatPortion",
    -- Pots of meat before and after cooking (user, 2026-12-21: a pot of meat in fat at -3 C read 44 hours): salted meat,
    -- raw fat, links in water.
    "TraditionalPreservationFishMeat.PotOfSaltedMeat", "TraditionalPreservationFishMeat.PotForgedSaltedMeat",
    "TraditionalPreservationFishMeat.PotOfPorkFat", "TraditionalPreservationFishMeat.PotForgedPorkFat",
    "TraditionalPreservationFishMeat.PotOfSuet", "TraditionalPreservationFishMeat.PotForgedSuet",
    "TraditionalPreservationFishMeat.PotOfSausage", "TraditionalPreservationFishMeat.PotForgedSausage",
    "TraditionalPreservationFishMeat.PotOfBloodSausage", "TraditionalPreservationFishMeat.PotForgedBloodSausage" }

-- Vanilla's other meat, seafood and meat dishes, raw or cooked, on the same curve (user, 2026-12-20: "I want vanilla
-- meat affected"). Salami and Pepperoni (long keepers already) and opened cans keep vanilla's clock.
F.FROST_VANILLA = { "Base.MincedMeat", "Base.MeatPatty", "Base.Smallanimalmeat", "Base.Smallbirdmeat", "Base.FrogMeat",
    "Base.Crayfish", "Base.Shrimp", "Base.Squid", "Base.SquidCalamari", "Base.Lobster", "Base.Oysters",
    "Base.Bacon", "Base.BaconRashers", "Base.BaconBits", "Base.Ham", "Base.HamSlice", "Base.Sausage", "Base.Hotdog",
    "Base.Hotdog_single", "Base.Baloney", "Base.BaloneySlice",
    "Base.ChickenNuggets", "Base.FishFried", "Base.FishFingers", "Base.MeatDumpling", "Base.ShrimpDumpling",
    "Base.OystersFried", "Base.ShrimpFried", "Base.ShrimpFriedCraft" }

-- The full types the curve keeps: vanilla's fish (F.FISH_ICONS) and cuts (F.MEAT_CUTS, the joints too),
-- F.FROST_VANILLA and F.FROST_RAW. Made on first use, as the lists are on the mod's table once TraditionalPreservationFishMeat.lua has run.
local frostKept
function F.frostKeptTypes()
    if not frostKept then
        frostKept = {}
        for _, list in ipairs({ F.FISH_ICONS, F.MEAT_CUTS, F.FROST_VANILLA, F.FROST_RAW }) do
            for _, fullType in ipairs(list) do frostKept[fullType] = true end
        end
    end
    return frostKept
end

-- Whether the sandbox lets frost keep raw meat and fish. On unless the option says otherwise.
function F.frostKeepsMeat()
    return F.optionOn("FrostKeepsMeat")
end

-- Takes hours of frost off an item's age, as a freezer would have kept it: at vanilla's pace (Food Spoilage
-- included), never below floorAge nor below 0. An item already younger than floorAge stays as it is.
function F.giveFrostBack(item, hours, floorAge)
    local age = item:getAge()
    local least = math.max(math.min(floorAge or 0, age), 0)
    item:setAge(math.max(age - hours / 24 * FluidAgeing.foodRotSpeed(), least))
end

-- Brings a raw piece's frost up to now at the place it was seen in last, and counts from where it is now (place, or
-- where the item is): the hours frozen since the last look age it nothing, never below the age it had then. The
-- sandbox off, the record still keeps up, and the item ages by vanilla's clock. Returns its frost record, or nil for
-- anything else and for a burnt piece (vanilla's clock). Cooked meat keeps on the curve too, as cooked meat does.
function F.keepFrozen(item, now, place)
    if not F.frostKeptTypes()[item:getFullType()] or item:isBurnt() then return nil end
    if F.reweighPot then F.reweighPot(item) end
    -- Vanilla's own hours first: the give-back below floors at the age of the last look, so hours vanilla adds after
    -- this look would never come back (FluidAgeing.ageNow).
    FluidAgeing.ageNow(item)
    now = now or getGameTime():getWorldAgeHours()
    local fire, holder
    if not place then place, fire, holder = FluidAgeing.placeOfItem(item) end
    local itemModData = item:getModData()
    local record = itemModData[F.FROST_KEY]
    place = place or (record and record.place) or Weather.DEFAULT_PLACE
    -- A record from before 0.4.127 counted frozen hours only (its process frostAt-2): it starts again from here.
    if not record or record.process ~= F.RAW_KEEP.process then
        record = Frost.newRecord(F.RAW_KEEP, now, place)
        itemModData[F.FROST_KEY] = record
    else
        -- A powered fridge or freezer is vanilla's: its own slowing (or stop) holds, nothing given back on top.
        local inVanillaCold = record.place == FluidAgeing.FRIDGE or record.place == FluidAgeing.FREEZER
        local hours = Frost.catchUp(record, F.RAW_KEEP, now, place, record)
        if hours > 0 and not inVanillaCold and F.frostKeepsMeat() then F.giveFrostBack(item, hours, record.itemAge) end
    end
    -- The age at this look: the next look's frost never takes it younger.
    record.itemAge = item:getAge()
    if holder then FluidAgeing.noteFire(record, fire, holder, now) end
    return record
end

-- The hours a raw piece's record has taken off its ageing in all (frozen hours count whole, a cold one's share), or nil
-- when it has none.
function F.frozenHours(item)
    local record = item:getModData()[F.FROST_KEY]
    return record and record.age
end
