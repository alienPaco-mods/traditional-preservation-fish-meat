-- Checks what butchering gives outside the game: a big animal's meat cuts are richer by its kind's factor (hunger,
-- calories and macros, not weight), fat and other parts aren't, other animals and loot meat are vanilla's, and new
-- Rabbit Meat gets a lean meat's values. Run from the mod folder: luajit tests/test_butcher.lua
local H = dofile((os.getenv("TPCORE") or "../TraditionalPreservationCore") .. "/tests/harness.lua")
local check = H.check
H.useModPaths()
H.installEvents()
instanceof = function() return false end

-- Vanilla's butchering as far as the wraps see it: addAnimalPart gives a row's items, each sized by modifyMeat.
local given
ButcheringUtil = {}
function ButcheringUtil.modifyMeat(item, size, meatRatio, hungerBoost)
    local ratio = size * meatRatio * (hungerBoost or 1)
    item:setHungChange(item:getBaseHunger() * ratio)
    item:setBaseHunger(item:getHungChange())
    item:setCalories(item:getCalories() * ratio)
    item:setProteins(item:getProteins() * ratio)
    item:setLipids(item:getLipids() * ratio)
    item:setCarbohydrates(item:getCarbohydrates() * ratio)
    return item.fullType
end
local function food(fullType, hunger, calories)
    local item = { fullType = fullType, hunger = hunger, base = hunger, calories = calories, proteins = 10, lipids = 5,
        carbs = 1, weight = 0.5, custom = false }
    function item:getActualWeight() return self.weight end
    function item:setActualWeight(v) self.weight = v end
    function item:setWeight(v) self.shownWeight = v end
    function item:setCustomWeight(v) self.custom = v end
    function item:getFullType() return self.fullType end
    function item:getHungChange() return self.hunger end
    function item:setHungChange(v) self.hunger = v end
    function item:getBaseHunger() return self.base end
    function item:setBaseHunger(v) self.base = v end
    function item:getCalories() return self.calories end
    function item:setCalories(v) self.calories = v end
    function item:getProteins() return self.proteins end
    function item:setProteins(v) self.proteins = v end
    function item:getLipids() return self.lipids end
    function item:setLipids(v) self.lipids = v end
    function item:getCarbohydrates() return self.carbs end
    function item:setCarbohydrates(v) self.carbs = v end
    return item
end
local VALUES = { ["Base.Beef"] = { -0.8, 440 }, ["TraditionalPreservationFishMeat.BeefSuet"] = { -0.1, 900 },
    ["Base.Venison"] = { -0.8, 440 }, ["Base.PorkChop"] = { -0.3, 150 }, ["Base.MuttonChop"] = { -0.3, 234 } }
function ButcheringUtil.addAnimalPart(part, player, carcass, fromGround)
    local item = food(part.item, VALUES[part.item][1], VALUES[part.item][2])
    local text = ButcheringUtil.modifyMeat(item, 1, 1, 1)
    table.insert(given, item)
    return text
end
package.loaded["Definitions/animal/ButcheringUtil"] = true
package.loaded["Definitions/animal/AnimalPartsDefinitions"] = true
package.loaded["Definitions/animal/AnimalAvatarDefinition"] = true
-- Vanilla's tables as far as the young meat and the hook need them: calves share one table of Steak and Beef rows.
local calfParts = { { item = "Base.Steak", minNb = 5, maxNb = 9 }, { item = "Base.Beef", minNb = 5, maxNb = 9 },
    { item = "Base.AnimalSinew", minNb = 1, maxNb = 3 } }
AnimalPartsDefinitions = { meat = {}, animals = {
    cowcalfangus = { parts = calfParts }, cowcalfholstein = { parts = calfParts },
    lambsuffolk = { parts = { { item = "Base.MuttonChop", minNb = 4, maxNb = 9 } } },
} }
AnimalAvatarDefinition = { cowcalf = { hook = true, butcherHookZoom = 2, animalPositionZ = 0.7 },
    lamb = { zoom = 14 }, piglet = { zoom = 12 }, rabkitten = { zoom = 20 } }

local params = {}
ScriptManager = { instance = { getItem = function(_, name)
    if name ~= "Base.Rabbitmeat" then return nil end
    return { DoParam = function(_, line) table.insert(params, line) end }
end } }

dofile("42/media/lua/shared/TraditionalPreservationFishMeatButcher.lua")
local F = TraditionalPreservationFishMeat

local function carcass(animalType, breed)
    return { getModData = function() return { AnimalType = animalType, AnimalBreed = breed } end }
end
local function butcher(animalType, item, breed)
    given = {}
    ButcheringUtil.addAnimalPart({ item = item }, nil, carcass(animalType, breed), false)
    return given[1]
end
local function near(a, b) return math.abs(a - b) < 1e-6 end

local beef = butcher("bull", "Base.Beef", "angus")
check("an Angus bull's Beef has 5.4 times the calories", near(beef.calories, 440 * 5.4))
check("and the hunger, its base hunger with it", near(beef.hunger, -0.8 * 5.4) and near(beef.base, -0.8 * 5.4))
check("and the macros", near(beef.proteins, 54) and near(beef.lipids, 27) and near(beef.carbs, 5.4))
check("and 1.4 times the weight, its own now", near(beef.weight, 0.7) and near(beef.shownWeight, 0.7) and beef.custom)
check("a Holstein's x11.05, a Simmental's x6.33", near(butcher("cow", "Base.Beef", "holstein").calories, 440 * 11.05)
    and near(butcher("bull", "Base.Beef", "simmental").calories, 440 * 6.33))
check("a Rambouillet ewe's x5.01, a Friesian lamb's x5.22, a Suffolk's its type's",
    near(butcher("ewe", "Base.MuttonChop", "rambouillet").calories, 234 * 5.01)
    and near(butcher("lamb", "Base.PorkChop", "friesian").calories, 150 * 5.22)
    and near(butcher("ewe", "Base.MuttonChop", "suffolk").calories, 234 * 2.3))
check("cattle of a breed not listed take the Angus's", near(butcher("cow", "Base.Beef", "highland").calories, 440 * 5.4))
local suet = butcher("bull", "TraditionalPreservationFishMeat.BeefSuet", "angus")
check("a bull's suet isn't meat: vanilla's calories and weight", near(suet.calories, 900) and suet.weight == 0.5)
local chop = butcher("sow", "Base.PorkChop")
check("a sow's chop x6.4, 1.4 times as heavy", near(chop.calories, 150 * 6.4) and near(chop.weight, 0.7))
check("a calf's x7.5, a sheep's x2.3, a lamb's x2.7", F.BUTCHER_FACTORS.cowcalf == 7.5 and F.BUTCHER_FACTORS.ewe == 2.3
    and F.BUTCHER_FACTORS.lamb == 2.7)
local venison = butcher("doe", "Base.Venison")
check("a deer's Venison x1.4, its weight vanilla's but its own (the food no longer weighs it)",
    near(venison.calories, 440 * 1.4) and near(venison.weight, 0.5) and venison.custom)
check("a fawn's is vanilla's", near(butcher("fawn", "Base.Venison").calories, 440) and butcher("fawn", "Base.Venison").weight == 0.5)
check("an unknown animal is vanilla's", near(butcher("raccoonboar", "Base.Beef").calories, 440)
    and butcher("raccoonboar", "Base.Beef").weight == 0.5)
-- The roof: above the typical animal (size x gene) the factor falls by the square of the excess, below nothing changes.
local function sized(animalType, breed, size, gene)
    return { getModData = function() return { AnimalType = animalType, AnimalBreed = breed, meatRatio = gene } end,
        getAnimalSize = function() return size end }
end
check("a typical Angus (0.9 x 0.85) takes the whole factor", near(F.butcherFactor(sized("bull", "angus", 0.9, 0.85)), 5.4))
check("a smaller one too", near(F.butcherFactor(sized("cow", "angus", 0.8, 0.75)), 5.4))
check("a big best-gene one (1.1 x 0.95) much less", near(F.butcherFactor(sized("bull", "angus", 1.1, 0.95)),
    5.4 * (0.765 / 1.045) ^ 2))
check("a Holstein's roof is its own breed's typical", near(F.butcherFactor(sized("cow", "holstein", 0.9, 0.45)), 11.05)
    and F.butcherFactor(sized("cow", "holstein", 0.9, 0.55)) < 11.05)
check("a pig of Jack's gene (0.9 x 0.99)", near(F.butcherFactor(sized("boar", "landrace", 0.9, 0.99)), 6.4 * (0.585 / 0.891) ^ 2))
check("never under vanilla's", F.butcherFactor(sized("doe", nil, 3, 1)) == 1)
local loot = food("Base.Beef", -0.8, 440)
ButcheringUtil.modifyMeat(loot, 1, 1, 1)
check("modifyMeat outside a butchering row leaves the cut vanilla's", near(loot.calories, 440))
local ok = pcall(ButcheringUtil.addAnimalPart, { item = "Base.Nothing" }, nil, carcass("bull"), false)
check("an error in a row is raised and the factor is let go", not ok and near(butcher("fawn", "Base.Venison").calories, 440))

check("lambs and piglets don't go on the hook (no hanging pose); one already hanging keeps a calf's placing",
    AnimalAvatarDefinition.lamb.hook == nil and AnimalAvatarDefinition.piglet.hook == nil
    and AnimalAvatarDefinition.piglet.butcherHookZoom == 2
    and AnimalAvatarDefinition.lamb.animalPositionZ == 0.7 and AnimalAvatarDefinition.lamb.zoom == 14
    and AnimalAvatarDefinition.rabkitten.hook == nil)

-- What doesn't fit goes on the floor at the player's feet, the last given first.
do
    local list = {}
    local floor = {}
    local unlimited = false
    local inv = { getItems = function() return { size = function() return #list end,
        get = function(_, i) return list[i + 1] end } end }
    function inv:Remove(item) for i, it in ipairs(list) do if it == item then table.remove(list, i) return end end end
    local function weight() local w = 0 for _, it in ipairs(list) do w = w + it.w end return w end
    function inv:getCapacityWeight() return unlimited and 0 or weight() end
    function inv:getMaxWeight() return 4 end          -- encumbered from here: not the limit
    function inv:getEffectiveCapacity() return 10 end
    local square = { AddWorldInventoryItem = function(_, item) table.insert(floor, item) end }
    local player = { getInventory = function() return inv end, getCurrentSquare = function() return square end,
        getInventoryWeight = function() return weight() end, getMaxWeight = function() return 10 end }
    sendRemoveItemFromContainer = function() end
    ZombRandFloat = ZombRandFloat or function(a) return a end
    for i = 1, 4 do table.insert(list, { w = 1, name = "old" .. i }) end
    for i = 1, 8 do table.insert(list, { w = 1, name = "meat" .. i }) end
    local dropped = F.dropOverflow(player, 4)
    check("over the limit, the last cuts given go on the floor until it fits", dropped == 2 and weight() == 10
        and floor[1].name == "meat8" and floor[2].name == "meat7")
    check("nothing that was carried before is dropped", F.dropOverflow(player, 4) == 0)
    for i = 1, 8 do table.insert(list, { w = 1, name = "more" .. i }) end
    list[1].w = 20
    F.dropOverflow(player, 10)
    check("only the row's own items go, even if still over", #floor == 10 and list[1].name == "old1")
    unlimited = true
    for i = 1, 30 do table.insert(list, { w = 1, name = "cheat" .. i }) end
    check("with unlimited carry nothing drops", F.dropOverflow(player, 10) == 0)
end

-- On the hook vanilla reads the display size (0.6) of the animal it made to show: a row is given at the size noted
-- when the animal died (modData.animalSize), then it's shown at 0.6 again with its own originalSize back.
do
    local data = { size = 0.6, original = 0.55 }   -- a new animal's starting size, not the cow's
    function data:getSize() return self.size end
    function data:getOriginalSize() return self.original end
    function data:setSizeForced(size) self.original, self.size = self.size, size end
    local modData = { AnimalType = "cow", AnimalBreed = "angus", animalSize = 1.0, originalSize = 0.88 }
    local hooked = { isOnHook = function() return true end, getData = function() return data end,
        getModData = function() return modData end, getAnimalSize = function() return data.size end }
    instanceof = function(object, class) return class == "IsoAnimal" and object.isOnHook ~= nil end
    local undo = F.trueSize(hooked)
    local seen = hooked:getAnimalSize()
    undo()
    check("a hooked animal is its own size (the corpse's, not its genetic full size) while the meat comes off", near(seen, 0.88))
    check("and shown at 0.6 again after, the shown animal's originalSize back", near(data.size, 0.6) and near(data.original, 0.55))
    check("on the ground nothing changes", F.trueSize({ getModData = function() return modData end }) == nil and F.trueSize(nil) == nil)
    modData.originalSize = 0.18
    data.size, data.original = 0.6, 0.55
    undo = F.trueSize(hooked)
    seen = hooked:getAnimalSize()
    undo()
    check("an unborn calf on the hook is its own small size too", near(seen, 0.18) and near(data.size, 0.6))
    modData.originalSize = 0.6
    check("an animal at its display size is left alone", F.trueSize(hooked) == nil)
end

check("the console line says what vanilla reads off a carcass", F.butcherLine({ getModData = function()
    return { AnimalType = "cow", AnimalBreed = "angus", originalSize = 0.88, animalSize = 1, meatRatio = 0.82, wasPregnant = true,
        pregnancyTime = 0.36, babiesNbr = 1 } end, getAnimalSize = function() return 0.6 end }, true)
    == "[TPFM] butchering cow angus on the ground: size 0.880 (vanilla reads 0.600), meat gene 0.820, wasPregnant true, "
    .. "pregnancyTime 0.36, babiesNbr 1")

-- The Hunting Knife: carried, unbroken, a tenth more of every graded meat row.
AnimalPartsDefinitions.meat["Base.Beef"] = { variants = {} }
local function carrier(fullType, broken)
    return { getInventory = function() return { getFirstTypeRecurse = function(_, wanted)
        if wanted ~= fullType then return nil end
        return { isBroken = function() return broken == true end }
    end } end }
end
local beefRow = { item = "Base.Beef", minNb = 10, maxNb = 18 }
local counted = F.knifeRow(beefRow, carrier("Base.KitchenKnife"), carcass("bull", "angus"))
check("cattle give half as many cuts again", near(counted.minNb, 15) and near(counted.maxNb, 27))
check("a Holstein 2.4 times, a Rambouillet 2.2", near(F.knifeRow(beefRow, nil, carcass("cow", "holstein")).minNb, 24)
    and near(F.knifeRow(beefRow, nil, carcass("ram", "rambouillet")).minNb, 22))
local both = F.knifeRow(beefRow, carrier("Base.HuntingKnife"), carcass("lamb"))
check("a lamb's a quarter more, a Hunting Knife's tenth on top", near(both.minNb, 10 * 1.25 * 1.1))
check("a deer's count is vanilla's", F.knifeRow(beefRow, nil, carcass("doe")) == beefRow)
local knifed = F.knifeRow(beefRow, carrier("Base.HuntingKnife"))
check("a Hunting Knife carried gives a tenth more Beef", near(knifed.minNb, 11) and near(knifed.maxNb, 19.8)
    and knifed.item == "Base.Beef")
check("vanilla's row itself is left as it was", beefRow.minNb == 10 and beefRow.maxNb == 18)
check("a forged one too", near(F.knifeRow(beefRow, carrier("Base.HuntingKnifeForged")).minNb, 11))
check("a broken one, another knife or none: vanilla's row", F.knifeRow(beefRow, carrier("Base.HuntingKnife", true)) == beefRow
    and F.knifeRow(beefRow, carrier("Base.KitchenKnife")) == beefRow and F.knifeRow(beefRow, nil) == beefRow)
local suetRow = { item = "TraditionalPreservationFishMeat.BeefSuet", minNb = 8, maxNb = 11 }
check("fat, casings and bones aren't meat: no more", F.knifeRow(suetRow, carrier("Base.HuntingKnife")) == suetRow)

-- A lamb on the ground keeps its hide (vanilla's babyLeather), a calf doesn't, nor a lamb on the hook.
local function body(animalType, leather)
    local data = { AnimalType = animalType, leather = leather }
    return { getModData = function() return data end }, data
end
local lambBody, lambData = body("lamb", true)
F.keepGroundHide(lambBody, true)
local calfBody, calfData = body("cowcalf", true)
F.keepGroundHide(calfBody, true)
local hookedLamb, hookedData = body("lamb", true)
F.keepGroundHide(hookedLamb, false)
local pigletBody, pigletData = body("piglet", true)
F.keepGroundHide(pigletBody, true)
check("a lamb or piglet butchered on the ground still gives its hide", lambData.babyLeather == true
    and pigletData.babyLeather == true)
check("a calf on the ground doesn't (vanilla's), nor a lamb on the hook (it gets it there)",
    calfData.babyLeather == nil and hookedData.babyLeather == nil)

H.fire("OnInitGlobalModData")
local A = AnimalPartsDefinitions.animals
local function only(parts, item)
    local n, row = 0, nil
    for _, part in ipairs(parts) do if part.item == item then n, row = n + 1, part end end
    return n, row
end
local n, row = only(A.cowcalfangus.parts, F.VEAL)
check("a calf gives Veal, 10 to 18, in place of its Steak and Beef", n == 1 and row.minNb == 10 and row.maxNb == 18
    and only(A.cowcalfangus.parts, "Base.Steak") == 0 and only(A.cowcalfholstein.parts, "Base.Beef") == 0)
check("its sinew stays, and vanilla's shared table is left as it was", only(A.cowcalfangus.parts, "Base.AnimalSinew") == 1
    and #calfParts == 3)
check("a lamb gives Lamb Chops in place of Mutton Chops", only(A.lambsuffolk.parts, F.LAMB_CHOP) == 1
    and only(A.lambsuffolk.parts, "Base.MuttonChop") == 0)
local veal = AnimalPartsDefinitions.meat[F.VEAL].variants
check("Veal is graded as vanilla's cuts: prime, average, poor", #veal == 3 and veal[1].hungerBoost == 3
    and veal[1].baseChance == 20 and veal[3].baseChance == nil and veal[2].extraName == "IGUI_AnimalMeat_MediumCut")
check("a calf's Veal is richer by its factor", near(butcher("cowcalf", "Base.Beef").calories, 440 * 7.5))
local set = table.concat(params, ";")
check("new Rabbit Meat is lean: 150 kcal, 29 g protein",
    set:find("Calories = 150", 1, true) and set:find("Proteins = 29", 1, true) and set:find("Lipids = 3.5", 1, true) ~= nil)

H.done()
