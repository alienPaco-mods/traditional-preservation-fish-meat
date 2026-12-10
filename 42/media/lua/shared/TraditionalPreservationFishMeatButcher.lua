-- Traditional Preservation (Fish & Meat): what butchering gives. Vanilla's cut counts stay; each animal's meat cuts are
-- richer by a factor of its kind, so a big animal is worth its size (vanilla: an Angus bull about 36,000 kcal at
-- Butchering 10, a rabbit 34,000). The factor multiplies a cut's hunger, calories and macros, not its weight (a bull's
-- meat comes off the hook into the inventory at once, and curing salt goes by weight). Only meat from butchering:
-- shop and loot meat stay vanilla's. Rabbit Meat's own values are vanilla's data error (969 kcal, 185 g protein a cut,
-- four steaks' worth) and are set to a lean meat's. The numbers were set with tools/butcher_yield.py.
require "Definitions/animal/ButcheringUtil"
require "Definitions/animal/AnimalPartsDefinitions"
require "Definitions/animal/AnimalAvatarDefinition"
local Wrap = require "TraditionalPreservationCore/Wrap"
require "TraditionalPreservationFishMeat/Common"

TraditionalPreservationFishMeat = TraditionalPreservationFishMeat or {}
local F = TraditionalPreservationFishMeat

-- By vanilla's animal type (a carcass's AnimalType), at Butchering 10 on the hook, typical size and meat gene: cattle
-- x3 (an Angus bull about 108,000 kcal, a Holstein about 47,000), pigs x2.2 (about 40,000), sheep x1.4 (20,000), a calf
-- x1.4 (20,000), a lamb x1.1 (10,000). Piglets, deer and birds as vanilla's (deer already about 29,000).
F.BUTCHER_FACTORS = { cow = 3, bull = 3, sow = 2.2, boar = 2.2, ewe = 1.4, ram = 1.4, cowcalf = 1.4, lamb = 1.1 }
-- The cuts a factor reaches: meat, not fat, bones or casings.
F.BUTCHER_CUTS = {
    ["Base.Steak"] = true, ["Base.Beef"] = true, ["Base.Pork"] = true, ["Base.PorkChop"] = true,
    ["Base.MuttonChop"] = true, ["Base.Venison"] = true,
    ["TraditionalPreservationFishMeat.Veal"] = true, ["TraditionalPreservationFishMeat.LambChop"] = true,
}
-- Rabbit Meat as a lean meat: 150 kcal a cut (vanilla's 969), mostly protein. A rabbit at Butchering 10 gives about
-- 4,000 to 5,000 kcal. Hunger stays vanilla's.
F.RABBIT_MEAT = "Base.Rabbitmeat"
F.RABBIT_MEAT_FOOD = { Calories = 150, Proteins = 29, Lipids = 3.5, Carbohydrates = 0 }

-- The factor for a carcass (an IsoDeadBody on the ground, an IsoAnimal on the hook), 1 for any other.
function F.butcherFactor(carcass)
    local modData = carcass and carcass:getModData()
    return modData and F.BUTCHER_FACTORS[modData["AnimalType"]] or 1
end

-- A cut's food times factor, as vanilla's modifyMeat sets it (hunger kept as its base too).
function F.richerCut(item, factor)
    if factor == 1 or not F.BUTCHER_CUTS[item:getFullType()] then return end
    item:setHungChange(item:getHungChange() * factor)
    item:setBaseHunger(item:getHungChange())
    item:setCalories(item:getCalories() * factor)
    item:setLipids(item:getLipids() * factor)
    item:setProteins(item:getProteins() * factor)
    item:setCarbohydrates(item:getCarbohydrates() * factor)
end

-- addAnimalPart gives one row of a carcass (both ways of butchering) and sizes each cut through modifyMeat, which
-- knows the item but not the carcass: the carcass's factor is held for the row.
-- A Hunting Knife carried (vanilla equips the first butchering tool it finds, which may be another) gives
-- HUNTING_KNIFE_BONUS times the meat cuts of every graded meat row (vanilla's AnimalPartsDefinitions.meat).
F.HUNTING_KNIVES = { "Base.HuntingKnife", "Base.HuntingKnifeForged" }
F.HUNTING_KNIFE_BONUS = 1.1
function F.carriesHuntingKnife(player)
    local inventory = player and player:getInventory()
    if not inventory then return false end
    for _, fullType in ipairs(F.HUNTING_KNIVES) do
        local knife = inventory:getFirstTypeRecurse(fullType)
        if knife and not knife:isBroken() then return true end
    end
    return false
end
function F.knifeRow(part, player)
    local meat = AnimalPartsDefinitions and AnimalPartsDefinitions.meat
    if not (meat and meat[part.item]) or not part.minNb or not F.carriesHuntingKnife(player) then return part end
    local row = {}
    for key, value in pairs(part) do row[key] = value end
    row.minNb = part.minNb * F.HUNTING_KNIFE_BONUS
    row.maxNb = (part.maxNb or part.minNb) * F.HUNTING_KNIFE_BONUS
    return row
end

-- A lamb butchered on the ground still gives its hide, as vanilla gives the young it can't hook (lambs go on the hook
-- now, which would have cost it: ground butchering gives no leather but a baby's). butcherAnimalFromGround gives the
-- parts rows before it looks at babyLeather, so the first row marks it. Calves stay vanilla's (no hide on the ground).
F.GROUND_HIDE_YOUNG = { lamb = true }
function F.keepGroundHide(carcass, fromGround)
    local modData = fromGround and carcass and carcass:getModData()
    if modData and F.GROUND_HIDE_YOUNG[modData["AnimalType"]] and modData["leather"] then modData["babyLeather"] = true end
end

local rowFactor = 1
Wrap.method("ButcheringUtil", "addAnimalPart", function(vanilla, part, player, carcass, fromGround)
    F.keepGroundHide(carcass, fromGround)
    local row = F.knifeRow(part, player)
    rowFactor = F.butcherFactor(carcass)
    local ok, text = pcall(vanilla, row, player, carcass, fromGround)
    rowFactor = 1
    if not ok then error(text, 0) end
    return text
end)
Wrap.method("ButcheringUtil", "modifyMeat", function(vanilla, item, ...)
    local text = vanilla(item, ...)
    F.richerCut(item, rowFactor)
    return text
end)

-- Young meat: a calf gives Veal in place of its Steak and Beef, a lamb Lamb Chops in place of Mutton Chops, as many as
-- vanilla's rows gave (a calf's two rows of 5 to 9 are one of 10 to 18). Each breed's own table (F.ownParts).
F.VEAL, F.LAMB_CHOP = "TraditionalPreservationFishMeat.Veal", "TraditionalPreservationFishMeat.LambChop"
F.YOUNG_MEAT = {
    { item = F.VEAL, minNb = 10, maxNb = 18, replaces = { "Base.Steak", "Base.Beef" },
        animals = { "cowcalfangus", "cowcalfsimmental", "cowcalfholstein" } },
    { item = F.LAMB_CHOP, minNb = 4, maxNb = 9, replaces = { "Base.MuttonChop" },
        animals = { "lambsuffolk", "lambrambouillet", "lambfriesian" } },
}
-- Prime, average and poor cuts as vanilla grades a Steak or a Mutton Chop (AnimalPartsDefinitions.meat), named
-- "Veal (Prime Cut)".
local function grades(item, baseName)
    local variants = {}
    for _, grade in ipairs({ { 20, 3, "IGUI_AnimalMeat_PrimeCut" }, { 50, 2, "IGUI_AnimalMeat_MediumCut" },
        { nil, 1, "IGUI_AnimalMeat_PoorCut" } }) do
        table.insert(variants, { item = item, baseChance = grade[1], hungerBoost = grade[2], baseName = baseName,
            extraName = grade[3] })
    end
    return { variants = variants }
end
function F.applyYoungMeat()
    if not AnimalPartsDefinitions then return end
    AnimalPartsDefinitions.meat = AnimalPartsDefinitions.meat or {}
    AnimalPartsDefinitions.meat[F.VEAL] = grades(F.VEAL, "IGUI_TraditionalPreservationFishMeat_AnimalMeat_Veal")
    AnimalPartsDefinitions.meat[F.LAMB_CHOP] = grades(F.LAMB_CHOP, "IGUI_TraditionalPreservationFishMeat_AnimalMeat_Lamb")
    for _, row in ipairs(F.YOUNG_MEAT) do
        for _, old in ipairs(row.replaces) do F.setPartRow(old, nil, nil, row.animals, false) end
        F.setPartRow(row.item, row.minNb, row.maxNb, row.animals)
    end
end

-- Lambs and piglets go on the Butchering Hook as calves and fawns do in vanilla (its x2.8 and leather), placed as a
-- calf is. Rabbits and birds stay on the ground: their grown ones don't go on it either.
F.HOOK_YOUNG = { "lamb", "piglet" }
function F.applyYoungHook()
    if not AnimalAvatarDefinition or not AnimalAvatarDefinition.cowcalf then return end
    local calf = AnimalAvatarDefinition.cowcalf
    for _, name in ipairs(F.HOOK_YOUNG) do
        local avatar = AnimalAvatarDefinition[name]
        if avatar and not avatar.hook then
            avatar.hook = true
            for _, field in ipairs({ "butcherHookZoom", "butcherHookXoffset", "butcherHookYoffset", "animalPositionSize",
                "animalPositionX", "animalPositionY", "animalPositionZ" }) do
                avatar[field] = calf[field]
            end
        end
    end
end

-- New Rabbit Meat gets the lean values (script units). Cuts already in a save keep theirs.
function F.applyRabbitMeat()
    local item = ScriptManager.instance:getItem(F.RABBIT_MEAT)
    if not item then return end
    for field, value in pairs(F.RABBIT_MEAT_FOOD) do item:DoParam(field .. " = " .. value) end
end

Events.OnInitGlobalModData.Add(F.applyRabbitMeat)
Events.OnInitGlobalModData.Add(F.applyYoungMeat)
F.applyYoungHook()
