-- Checks what butchering gives outside the game: a big animal's meat cuts are richer by its kind's factor (hunger,
-- calories and macros, not weight), fat and other parts aren't, other animals and loot meat are vanilla's, and new
-- Rabbit Meat gets a lean meat's values. Run from the mod folder: luajit tests/test_butcher.lua
local H = dofile((os.getenv("TPCORE") or "../TraditionalPreservationCore") .. "/tests/harness.lua")
local check = H.check
H.useModPaths()
H.installEvents()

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
        carbs = 1, weight = 0.5 }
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
    ["Base.Venison"] = { -0.8, 440 }, ["Base.PorkChop"] = { -0.3, 150 } }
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

local function carcass(animalType)
    return { getModData = function() return { AnimalType = animalType } end }
end
local function butcher(animalType, item)
    given = {}
    ButcheringUtil.addAnimalPart({ item = item }, nil, carcass(animalType), false)
    return given[1]
end
local function near(a, b) return math.abs(a - b) < 1e-6 end

local beef = butcher("bull", "Base.Beef")
check("a bull's Beef has three times the calories", near(beef.calories, 1320))
check("and three times the hunger, its base hunger with it", near(beef.hunger, -2.4) and near(beef.base, -2.4))
check("and the macros", near(beef.proteins, 30) and near(beef.lipids, 15) and near(beef.carbs, 3))
check("its weight stays vanilla's", beef.weight == 0.5)
check("a bull's suet isn't meat: vanilla's", near(butcher("bull", "TraditionalPreservationFishMeat.BeefSuet").calories, 900))
check("a sow's chop x2.2", near(butcher("sow", "Base.PorkChop").calories, 330))
check("a calf's x1.4 and a lamb's x1.1", F.BUTCHER_FACTORS.cowcalf == 1.4 and F.BUTCHER_FACTORS.lamb == 1.1)
check("a deer's Venison is vanilla's", near(butcher("doe", "Base.Venison").calories, 440))
check("an unknown animal is vanilla's", near(butcher("raccoonboar", "Base.Beef").calories, 440))
local loot = food("Base.Beef", -0.8, 440)
ButcheringUtil.modifyMeat(loot, 1, 1, 1)
check("modifyMeat outside a butchering row leaves the cut vanilla's", near(loot.calories, 440))
local ok = pcall(ButcheringUtil.addAnimalPart, { item = "Base.Nothing" }, nil, carcass("bull"), false)
check("an error in a row is raised and the factor is let go", not ok and near(butcher("doe", "Base.Venison").calories, 440))

check("lambs and piglets go on the hook, placed as a calf; rabbit kittens don't",
    AnimalAvatarDefinition.lamb.hook == true and AnimalAvatarDefinition.piglet.butcherHookZoom == 2
    and AnimalAvatarDefinition.lamb.animalPositionZ == 0.7 and AnimalAvatarDefinition.lamb.zoom == 14
    and AnimalAvatarDefinition.rabkitten.hook == nil)

-- The Hunting Knife: carried, unbroken, a tenth more of every graded meat row.
AnimalPartsDefinitions.meat["Base.Beef"] = { variants = {} }
local function carrier(fullType, broken)
    return { getInventory = function() return { getFirstTypeRecurse = function(_, wanted)
        if wanted ~= fullType then return nil end
        return { isBroken = function() return broken == true end }
    end } end }
end
local beefRow = { item = "Base.Beef", minNb = 10, maxNb = 18 }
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
check("a lamb butchered on the ground still gives its hide", lambData.babyLeather == true)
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
check("a calf's Veal is richer by its factor", near(butcher("cowcalf", "Base.Beef").calories, 440 * 1.4))
local set = table.concat(params, ";")
check("new Rabbit Meat is lean: 150 kcal, 29 g protein",
    set:find("Calories = 150", 1, true) and set:find("Proteins = 29", 1, true) and set:find("Lipids = 3.5", 1, true) ~= nil)

H.done()
