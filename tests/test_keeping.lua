-- Checks the foods kept by place (TraditionalPreservationFishMeatKeeping.lua): the agreed days at each place, never
-- worse than vanilla but the dry ones in a fridge, slices on their piece's curve, a first look starting from the age
-- the food has, and the sandbox off. Run from the mod folder: luajit tests/test_keeping.lua
local H = dofile((os.getenv("TPCORE") or "../TraditionalPreservationCore") .. "/tests/harness.lua")
local check, near = H.check, H.near
H.useModPaths()
H.installClock(0)
H.installModData()
H.installEvents()

dofile("42/media/lua/shared/TraditionalPreservationFishMeatKeeping.lua")
local F = TraditionalPreservationFishMeat

local function food(fullType, offAge, offAgeMax, age)
    local self = { fullType = fullType, offAge = offAge, offAgeMax = offAgeMax, age = age or 0, modData = {} }
    function self:getFullType() return self.fullType end
    function self:getOffAge() return self.offAge end
    function self:getOffAgeMax() return self.offAgeMax end
    function self:setOffAge(x) self.offAge = x end
    function self:setOffAgeMax(x) self.offAgeMax = x end
    function self:getAge() return self.age end
    function self:setAge(x) self.age = x end
    function self:getModData() return self.modData end
    function self:getContainer() return self.container end
    function self:getOutermostContainer() return nil end
    function self:getWorldItem() return nil end
    function self:getDisplayName() return self.fullType end
    function self:isBurnt() return self.burnt == true end
    return self
end

local function days(fullType, offAge, celsius)
    return F.keptDaysFresh(food(fullType, offAge, offAge * 2), celsius)
end
local SLICE = "TraditionalPreservationFishMeat.SmokedSausageSlice"

-- The agreed days fresh (user, session 92), vanilla's in a warm room
check("Salt Dried fish and Charque: 120 warm, 180 cool, in a basement and in a fridge (capped: its damp)",
    near(days(F.SALT_DRIED, 120, 22), 120) and near(days(F.SALT_DRIED, 120, 15), 180) and near(days(F.SALT_DRIED, 120, 8), 180)
    and near(days(F.SALT_DRIED, 120, 4), 180) and near(days(F.CHARQUE, 120, 4), 180))
check("stockfish: 365 warm, 450 cool, 365 in a damp basement and a fridge",
    near(days(F.COLD_DRIED, 365, 22), 365) and near(days(F.COLD_DRIED, 365, 15), 450)
    and near(days(F.COLD_DRIED, 365, 8), 365) and near(days(F.COLD_DRIED, 365, 4), 365))
check("Cold Smoked fish: 120, 150, 180, 600", near(days(F.COLD_FISH_OUT, 120, 22), 120) and near(days(F.COLD_FISH_OUT, 120, 15), 150)
    and near(days(F.COLD_FISH_OUT, 120, 8), 180) and near(days(F.COLD_FISH_OUT, 120, 4), 600))
check("Dry Cured meat: 120, 180, 240, 600", near(days(F.DRY_CURED, 120, 22), 120) and near(days(F.DRY_CURED, 120, 15), 180)
    and near(days(F.DRY_CURED, 120, 8), 240) and near(days(F.DRY_CURED, 120, 4), 600))
check("Country Ham: 180, 270, 365, 900", near(days(F.COUNTRY_HAM, 180, 22), 180) and near(days(F.COUNTRY_HAM, 180, 15), 270)
    and near(days(F.COUNTRY_HAM, 180, 8), 365) and near(days(F.COUNTRY_HAM, 180, 4), 900))
check("Smoked Sausage: 14, 21, 30, 70", near(days(F.SMOKED_SAUSAGE, 14, 22), 14) and near(days(F.SMOKED_SAUSAGE, 14, 15), 21)
    and near(days(F.SMOKED_SAUSAGE, 14, 8), 30) and near(days(F.SMOKED_SAUSAGE, 14, 4), 70))
check("Smoked Blood Sausage: 21, 30, 45, 105", near(days(F.SMOKED_BLOOD_SAUSAGE, 21, 22), 21)
    and near(days(F.SMOKED_BLOOD_SAUSAGE, 21, 15), 30) and near(days(F.SMOKED_BLOOD_SAUSAGE, 21, 8), 45)
    and near(days(F.SMOKED_BLOOD_SAUSAGE, 21, 4), 105))
check("Hot Smoked fish and meat: 7, 10, 14, 35", near(days(F.HOT_FISH, 7, 22), 7) and near(days(F.HOT_MEAT, 7, 15), 10)
    and near(days(F.HOT_MEAT, 7, 8), 14) and near(days(F.HOT_FISH, 7, 4), 35))
check("a slice keeps on its piece's curve over its own days: a hot smoked slice (3 days) 15 in a fridge, a ham slice "
    .. "(90) a whole year's share in a basement", near(days(F.HOT_SLICE, 3, 4), 15) and near(days(F.HAM_SLICE, 90, 8), 182.5)
    and near(days(SLICE, 14, 8), 30))

-- Never worse than vanilla; the six moist ones never worse than vanilla's fridge in one
local worst = 0
for name, kept in pairs(F.KEPT_FOODS) do
    for celsius = -30, 45 do worst = math.max(worst, kept.keeper.ageRate(celsius)) end
    if name ~= "saltDried" and name ~= "stockfish" then
        check(name .. ": a fridge as vanilla's (0.2 a day)", near(kept.keeper.ageRate(4), 0.2))
    end
end
check("no food anywhere ages faster than vanilla", worst <= 1 + 1e-9)
check("colder than a fridge slopes to nothing frozen (-2 C and below), hotter than a warm room a warm room",
    F.KEPT_FOODS.dryCured.keeper.ageRate(-20) == 0 and F.KEPT_FOODS.dryCured.keeper.ageRate(-2) == 0
    and F.KEPT_FOODS.dryCured.keeper.ageRate(1) > 0 and F.KEPT_FOODS.dryCured.keeper.ageRate(1) < F.KEPT_FOODS.dryCured.keeper.ageRate(4)
    and F.KEPT_FOODS.dryCured.keeper.ageRate(40) == 1)
check("between the points a day counts by a straight line",
    near(F.KEPT_FOODS.countryHam.keeper.ageRate(11.5), (180 / 365 + 180 / 270) / 2))

-- Keeping
local ham = food(F.COUNTRY_HAM, 180, 365, 20)
local fridgeHam = food(F.COUNTRY_HAM, 180, 365, 20)
local frozen = food(F.SMOKED_SAUSAGE, 14, 30, 2)
local burnt = food(F.HOT_MEAT, 7, 14, 1)
burnt.burnt = true
check("the first look starts the clock from the age it has (a food from an older save keeps its days so far)",
    F.keepFood(ham, 0, "Basement") ~= nil and ham.age == 20 and ham.modData[F.KEPT_KEY].base == 20)
F.keepFood(fridgeHam, 0, "Fridge")
F.keepFood(frozen, 0, "Freezer")
check("burnt food goes by vanilla's clock", F.keepFood(burnt, 0, "Basement") == nil and burnt.modData[F.KEPT_KEY] == nil)
check("another type is not kept", F.keepFood(food(F.CURED_MEAT, 7, 14), 0, "Basement") == nil)
for hour = 1, 240 do F.recordKept(hour, 10) end
F.keepFood(fridgeHam, 240)
F.keepFood(frozen, 240)
check("ten days in a fridge age a ham two", near(fridgeHam.age, 22, 1e-6))
check("a freezer stops it", near(frozen.age, 2))
F.keepFood(ham, 240)
local rate = F.KEPT_FOODS.countryHam.keeper.rate("Basement")
check("ten days in a basement age it by the basement's rate", rate < 1 and near(ham.age, 20 + 10 * rate, 1e-6))

-- Maturing and ageing count at vanilla's pace, not the keeping's (user, session 93: option 2)
check("ten days in a basement: 10 days of maturing from the age at its first look (20), though the keeping counted less", near(F.maturingAge(ham), 30, 1e-6)
    and ham.age < 30)
check("ten days in a fridge: 2 days of maturing (vanilla's fridge), in a freezer none",
    near(F.maturingAge(fridgeHam), 22, 1e-6) and near(F.maturingAge(frozen), 2, 1e-6))
local fish = food(F.COLD_DRIED, 365, 540, 0)
F.keepFood(fish, 240, "Fridge")
for hour = 241, 480 do F.recordKept(hour, 10) end
F.keepFood(fish, 480, "Sheltered")
check("stockfish in a fridge ripens at vanilla's fridge pace, not the damp cap's (a fifth)",
    near(F.maturingAge(fish), 2, 1e-6) and near(fish.age, 10, 1e-6))

-- The console's and the maturing's: an age set goes on the clock, so the next look keeps it
-- (the stockfish's days ran every ledger on to hour 480)
H.setHours(480)
F.keepFood(ham, 480)
local ageWas, maturingWas = ham.age, F.maturingAge(ham)
F.setFoodAge(ham, 100)
F.keepFood(ham, 480)
check("an age set on a kept food stays at the next look", near(ham.age, 100, 1e-6))
check("and the maturing age moves by as much", near(F.maturingAge(ham), maturingWas + 100 - ageWas, 1e-6))
maturingWas = F.maturingAge(ham)
F.ageFood(ham, 10)
check("the console's ageing: 10 days of maturing in the basement, the keeping at the basement's rate",
    near(F.maturingAge(ham), maturingWas + 10, 1e-6) and near(ham.age, 100 + 10 * rate, 1e-6))

-- Off in the sandbox
SandboxVars = { TraditionalPreservationFishMeat = { CuredFoodsByPlace = false } }
local plain = food(F.SALT_DRIED, 120, 180, 5)
check("off, a food gets no clock", F.keepFood(plain, 240, "Basement") == nil and plain.modData[F.KEPT_KEY] == nil)
F.setFoodAge(plain, 9)
check("and an age set is the age", plain.age == 9)
ham.age = 150
check("off, maturing reads the item's own age", F.maturingAge(ham) == 150)
SandboxVars = nil

H.done()
