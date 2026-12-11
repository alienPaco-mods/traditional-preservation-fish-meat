-- Traditional Preservation (Fish & Meat): the dried, smoked and cured foods keep by place, on TP Core's PlaceKeeping,
-- as Fruits and Vegetables' root cellar does (session 93). Each food has its days fresh at four temperatures (a fridge's
-- 4 C, a basement about 8 C, a cool room 15 C, a warm room 22 C); vanilla's own days are the warm room's, and no place
-- keeps worse than vanilla does, but for the dry ones in a fridge: Salt Dried fish, Charque and stockfish pick up its
-- damp, so a fridge keeps them as a basement does (user, session 92: "cap lower"). The rest keep at least vanilla's
-- fridge there (five times the warm room). A day counts as vanilla's days fresh over the place's days fresh, joined by
-- straight lines between the four; colder than 4 C slopes down to nothing at MEAT_FREEZE_C (-2 C: frozen, it keeps as
-- in a freezer; user, 2026-12-20, smoked pork at -4 C aged at the fridge's rate), warmer than 22 C as 22 C; a powered
-- freezer stops it.
-- The stale stretch is the script's, at the place's rate too. No frost damage (dried and salted foods barely suffer
-- it). A slice keeps on its whole piece's curve, over its own shorter days. Burnt food goes by vanilla's clock.
-- Stockfish ripening and dry cured meat ageing don't follow the keeping (user, session 93: option 2): they count on a
-- clock of their own at vanilla's pace (F.maturingAge: a day a day, a powered fridge's share, nothing in a freezer),
-- so their 60, 30 and 90 days hold in any room.
-- Required by TraditionalPreservationFishMeat.lua.
require "TraditionalPreservationFishMeat/Common"
TraditionalPreservationFishMeat = TraditionalPreservationFishMeat or {}
local F = TraditionalPreservationFishMeat
local PlaceKeeping = require "TraditionalPreservationCore/PlaceKeeping"
local FluidAgeing = require "TraditionalPreservationCore/FluidAgeing"

F.KEPT_TEMPERATURES = { 4, 8, 15, 22 }
-- Days fresh at 4, 8, 15 and 22 C (agreed with the user, session 92); vanilla is the whole piece's script DaysFresh,
-- which 22 C keeps. types: the full types on that curve, whole pieces and their slices.
F.KEPT_FOODS = {
    saltDried = { vanilla = 120, days = { 180, 180, 180, 120 },
        types = { F.SALT_DRIED, F.CHARQUE } },
    stockfish = { vanilla = 365, days = { 365, 365, 450, 365 },
        types = { F.COLD_DRIED } },
    coldSmoked = { vanilla = 120, days = { 600, 180, 150, 120 },
        types = { F.COLD_FISH_OUT } },
    dryCured = { vanilla = 120, days = { 600, 240, 180, 120 },
        types = { F.DRY_CURED, F.DRY_CURED_SLICE } },
    countryHam = { vanilla = 180, days = { 900, 365, 270, 180 },
        types = { F.COUNTRY_HAM, F.HAM_SLICE } },
    smokedSausage = { vanilla = 14, days = { 70, 30, 21, 14 },
        types = { F.SMOKED_SAUSAGE, "TraditionalPreservationFishMeat.SmokedSausageSlice" } },
    smokedBloodSausage = { vanilla = 21, days = { 105, 45, 30, 21 },
        types = { F.SMOKED_BLOOD_SAUSAGE, "TraditionalPreservationFishMeat.SmokedBloodSausageSlice" } },
    hotSmoked = { vanilla = 7, days = { 35, 14, 10, 7 },
        types = { F.HOT_FISH, F.HOT_MEAT, F.HOT_SLICE } },
}
F.KEPT_KEY = "tpfmKeepByPlace"     -- the item's clock in its modData; never rename once the mod is out
F.KEPT_LEDGER_KEY = "TraditionalPreservationFishMeatKept"
-- The age maturing and ageing read while kept by place: vanilla's age, as it would be on vanilla's clock (modData).
F.MATURING_KEY = "tpfmMaturingAge"     -- never rename once the mod is out

-- The sandbox's "Dried, smoked and cured foods keep by place"; off, they keep as vanilla's.
function F.keptByPlace()
    return F.optionOn("CuredFoodsByPlace")
end

-- A curve of days of vanilla age a day counts as, from days fresh at F.KEPT_TEMPERATURES, down to nothing frozen.
-- Never faster than vanilla.
function F.keptCurve(vanilla, days)
    local curve = { { F.MEAT_FREEZE_C or -2, 0 } }
    for index, celsius in ipairs(F.KEPT_TEMPERATURES) do
        table.insert(curve, { celsius, math.min(vanilla / days[index], 1) })
    end
    return curve
end

-- Each food's keeper, and the set of every type kept (F.KEPT_TYPES: { [fullType] = keeper }).
F.KEPT_TYPES = {}
for name, food in pairs(F.KEPT_FOODS) do
    food.keeper = PlaceKeeping.new({
        process = "kept" .. name, curve = F.keptCurve(food.vanilla, food.days), ledgerKey = F.KEPT_LEDGER_KEY .. name,
        modDataKey = F.KEPT_KEY, enabled = F.keptByPlace,
    })
    food.typeSet = {}
    for _, fullType in ipairs(food.types) do
        food.typeSet[fullType] = true
        F.KEPT_TYPES[fullType] = food.keeper
    end
end

-- The keeper of an item, or nil for one that isn't kept by place (another type, or burnt).
function F.keptKeeper(item)
    local keeper = F.KEPT_TYPES[item:getFullType()]
    if not keeper or item:isBurnt() then return nil end
    return keeper
end

-- Adds a stretch of weather to every keeper's ledger (every ten minutes, from a Weather.onReading).
function F.recordKept(now, temperature)
    for _, food in pairs(F.KEPT_FOODS) do food.keeper.recordWeather(now, temperature) end
end

-- Brings a kept food's age up to now at the place it was seen in last, and counts from where it is now (place, or
-- where the item is). The first look starts its clock from the age it has. Returns its clock, or nil when it isn't
-- kept (the sandbox off, another type, burnt).
-- The maturing age moves on at vanilla's pace for the place it was in since the last look.
function F.keepFood(item, now, place)
    local keeper = F.keptKeeper(item)
    if not keeper then return nil end
    now = now or getGameTime():getWorldAgeHours()
    local itemModData = item:getModData()
    local before = itemModData[F.KEPT_KEY]
    local seen = before and before.fluidAge
    local hour, was = seen and seen.hour, seen and seen.place
    local clock = keeper.keep(item, now, place)
    if not clock then return nil end
    local maturing = itemModData[F.MATURING_KEY]
    if not maturing or not hour then
        itemModData[F.MATURING_KEY] = maturing or item:getAge()
    else
        itemModData[F.MATURING_KEY] = maturing + math.max(now - hour, 0) / 24 * FluidAgeing.vanillaRate(was)
    end
    return clock
end

-- The age a food's maturing or ageing reads (stockfish's matureAge, dry cured meat's agedFrom): vanilla's age, kept
-- on its own while the food keeps by place; the item's age otherwise.
function F.maturingAge(item)
    local maturing = F.keptByPlace() and item:getModData()[F.MATURING_KEY]
    return maturing or item:getAge()
end

-- Sets a food's age (days): on its keeper's clock when kept by place, so the next look doesn't undo it; the maturing
-- age moves by as much.
function F.setFoodAge(item, age)
    local keeper = F.keptKeeper(item)
    if keeper and F.keepFood(item) then
        local itemModData = item:getModData()
        itemModData[F.MATURING_KEY] = itemModData[F.MATURING_KEY] + age - item:getAge()
        keeper.setAge(item, age)
        return
    end
    item:setAge(age)
end

-- Ages a kept food by days at its place now (the console's): its keeping at the place's rate, its maturing at
-- vanilla's. Returns its clock, or nil when it isn't kept.
function F.ageFood(item, days)
    local keeper = F.keptKeeper(item)
    local clock = keeper and F.keepFood(item)
    if not clock then return nil end
    local itemModData = item:getModData()
    itemModData[F.MATURING_KEY] = itemModData[F.MATURING_KEY] + days * FluidAgeing.vanillaRate(keeper.active(clock).place)
    return keeper.age(item, days)
end

-- Days fresh a kept food keeps at a temperature (the console's).
function F.keptDaysFresh(item, celsius)
    local keeper = F.keptKeeper(item)
    if not keeper then return nil end
    local rate = keeper.ageRate(celsius)
    return rate > 0 and item:getOffAge() / rate or math.huge
end
