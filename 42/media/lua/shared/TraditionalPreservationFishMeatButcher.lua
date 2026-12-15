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

-- Targets at Butchering 10 on the hook, typical size and the breed's average meat gene (user, 2026-12-11; a bull's
-- whole life fed, 300,000 the roof): Angus 300,000 kcal, Simmental 225,000, Holstein 220,000, a calf 70,000, a pig
-- 90,000, a Suffolk sheep 40,000 and lamb 32,000 (the wool and milk sheep less, by their gene), a deer 40,000. Each
-- animal type has three factors on its graded meat: more cuts (COUNT, on the row's numbers), heavier cuts (WEIGHT) and
-- richer ones (CALORIES on hunger, calories and macros). Cattle by breed: vanilla's meat gene (Angus 0.85, Simmental
-- 0.65, Holstein 0.45 on average) already cuts their count, size and grade. Piglets, fawns, rabbits and birds have
-- none (a rabbit about 3,000 to 5,000 with F.RABBIT_MEAT_FOOD). tools/butcher_yield.py solves them.
F.BUTCHER_COUNT = { cow = 1.5, bull = 1.5, sow = 1.5, boar = 1.5, cowcalf = 1.25, ewe = 1.25, ram = 1.25, lamb = 1.25 }
-- Weight: a vanilla cut with no weight of its own weighs its script weight times the food it holds against the
-- script's (Food.getActualWeight), so vanilla's cuts already grow with the animal's size, gene and grade (a big cow's
-- Prime Beef about 1.0). The factor goes on that: an Angus's meat about 95 in all, a pig's about 40, a sheep's 22.
F.BUTCHER_WEIGHT = { cow = 1.4, bull = 1.4, sow = 1.4, boar = 1.4, cowcalf = 1.2 }
F.BUTCHER_FACTORS = { cow = 5.4, bull = 5.4, sow = 6.4, boar = 6.4, cowcalf = 7.5, ewe = 2.3, ram = 2.3, lamb = 2.7,
    doe = 1.4, buck = 1.4 }
-- By breed, where vanilla's meat gene says more than the real animal (user, 2026-12-11): a Holstein gives about three
-- quarters of an Angus's beef and a Rambouillet or Friesian sheep most of a Suffolk's, not a half and a fifth. More
-- cuts for those (vanilla's gene cut their count), then the calories to their targets: Simmental 225,000, Holstein
-- 220,000, Rambouillet 34,000 (lamb 27,000), Friesian 30,000 (lamb 24,000). A breed not listed takes its type's.
local CATTLE_COUNT = { simmental = 1.85, holstein = 2.4 }
local CATTLE = { angus = 5.4, simmental = 6.33, holstein = 11.05 }
local SHEEP_COUNT = { rambouillet = 2.2, friesian = 2.2 }
F.BUTCHER_BREED_COUNT = { cow = CATTLE_COUNT, bull = CATTLE_COUNT, ewe = SHEEP_COUNT, ram = SHEEP_COUNT, lamb = SHEEP_COUNT }
F.BUTCHER_BREED_FACTORS = { cow = CATTLE, bull = CATTLE, ewe = { rambouillet = 5.01, friesian = 4.42 },
    ram = { rambouillet = 5.01, friesian = 4.42 }, lamb = { rambouillet = 5.87, friesian = 5.22 } }

-- A type's number, or its breed's (tables of BUTCHER_BREED_*).
local function byBreed(byType, byTypeBreed, modData)
    local breeds = byTypeBreed[modData["AnimalType"]]
    return breeds and breeds[modData["AnimalBreed"]] or byType[modData["AnimalType"]]
end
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

-- The roof (user: "300k is a good roof"): vanilla's yield climbs with about the square of size x meat gene (more cuts,
-- bigger, more of them Prime), so a big Angus of the best gene would give about 630,000. Above the typical animal the
-- factors were set for (size x gene, BUTCHER_TYPICAL) the calorie factor falls by the square of the excess: a big
-- best-gene Angus about 340,000, a pig of gene 0.99 about 110,000. Below it nothing changes.
F.BUTCHER_TYPICAL = { cow = 0.765, bull = 0.765, cowcalf = 0.65, sow = 0.585, boar = 0.585, ewe = 0.85, ram = 0.85,
    lamb = 0.85, doe = 0.81, buck = 0.81 }
local CATTLE_TYPICAL = { angus = 0.765, simmental = 0.585, holstein = 0.405 }
local SHEEP_TYPICAL = { suffolk = 0.85, rambouillet = 0.45, friesian = 0.45 }
F.BUTCHER_BREED_TYPICAL = { cow = CATTLE_TYPICAL, bull = CATTLE_TYPICAL, ewe = SHEEP_TYPICAL, ram = SHEEP_TYPICAL,
    lamb = SHEEP_TYPICAL }
function F.roofShare(carcass, modData)
    local typical = byBreed(F.BUTCHER_TYPICAL, F.BUTCHER_BREED_TYPICAL, modData)
    local size = carcass.getAnimalSize and carcass:getAnimalSize()
    local gene = modData["meatRatio"]
    if not typical or not size or not gene or gene <= 0 then return 1 end
    return math.min(1, (typical / (size * gene)) ^ 2)
end

-- A carcass's (an IsoDeadBody on the ground, an IsoAnimal on the hook) calorie factor, under the roof, and its weight
-- factor; 1 for any other animal.
function F.butcherFactor(carcass)
    local modData = carcass and carcass:getModData()
    if not modData then return 1 end
    local factor = byBreed(F.BUTCHER_FACTORS, F.BUTCHER_BREED_FACTORS, modData)
    if not factor then return 1 end
    return math.max(1, factor * F.roofShare(carcass, modData))
end
function F.butcherWeight(carcass)
    local modData = carcass and carcass:getModData()
    return modData and F.BUTCHER_WEIGHT[modData["AnimalType"]] or 1
end

-- A cut's food times factor, as vanilla's modifyMeat sets it (hunger kept as its base too), and its weight times
-- weight: its weight as vanilla left it (by its food, before the factor), fixed as its own so the richer food doesn't
-- make it heavier still.
function F.richerCut(item, factor, weight)
    if not F.BUTCHER_CUTS[item:getFullType()] then return end
    weight = weight or 1
    item:setActualWeight(item:getActualWeight() * weight)
    item:setWeight(item:getActualWeight())
    item:setCustomWeight(true)
    if factor == 1 then return end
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
-- The row vanilla gets: a graded meat row's numbers times the animal's COUNT and the Hunting Knife's bonus; any other
-- row, and vanilla's own table, left as they are.
function F.knifeRow(part, player, carcass)
    local meat = AnimalPartsDefinitions and AnimalPartsDefinitions.meat
    if not (meat and meat[part.item]) or not part.minNb then return part end
    local modData = carcass and carcass:getModData()
    local more = (modData and byBreed(F.BUTCHER_COUNT, F.BUTCHER_BREED_COUNT, modData) or 1)
        * (F.carriesHuntingKnife(player) and F.HUNTING_KNIFE_BONUS or 1)
    if more == 1 then return part end
    local row = {}
    for key, value in pairs(part) do row[key] = value end
    row.minNb = part.minNb * more
    row.maxNb = (part.maxNb or part.minNb) * more
    return row
end

-- A lamb or piglet butchered on the ground still gives its hide, as vanilla gives the young it can't hook (ground
-- butchering gives no leather but a baby's; neither goes on the hook: user, 2026-12-15, vanilla has no hanging pose for
-- them). butcherAnimalFromGround gives the parts rows before it looks at babyLeather, so the first row marks it. Calves
-- stay vanilla's (on the hook for their hide).
F.GROUND_HIDE_YOUNG = { lamb = true, piglet = true }
function F.keepGroundHide(carcass, fromGround)
    local modData = fromGround and carcass and carcass:getModData()
    if modData and F.GROUND_HIDE_YOUNG[modData["AnimalType"]] and modData["leather"] then modData["babyLeather"] = true end
end

-- What butchering gives that the player can't carry (over their weight limit) goes on the floor at their feet, the
-- last given first: a bull's meat is about 90 weight. A row's items are added at the end of the inventory's list.
-- The weight is the inventory's getCapacityWeight (0 with unlimited carry), against its getEffectiveCapacity, the most
-- it holds (50 for a player: getMaxWeight, about 12, is only where being encumbered starts).
function F.dropOverflow(player, before)
    local inventory = player and player:getInventory()
    local square = player and player:getCurrentSquare()
    if not inventory or not square then return 0 end
    local items, dropped = inventory:getItems(), 0
    for i = items:size() - 1, before, -1 do
        if inventory:getCapacityWeight() <= inventory:getEffectiveCapacity(player) then break end
        local item = items:get(i)
        inventory:Remove(item)
        sendRemoveItemFromContainer(inventory, item)
        square:AddWorldInventoryItem(item, ZombRandFloat(0.2, 0.8), ZombRandFloat(0.2, 0.8), 0)
        dropped = dropped + 1
    end
    return dropped
end

-- Vanilla's hook makes a new animal to show (ButcheringUtil.createAnimalForHook), sized to the avatar's
-- animalPositionSize (0.6 for cattle and sheep), and addAnimalPart reads its getAnimalSize(): everything on the hook
-- was butchered as size 0.6 (the long save's Angus cow, 0.88: two thirds of her meat). The animal's own size is only in
-- the carcass's modData: originalSize, the corpse's size as it went on the hook (0.882 for that cow; animalSize, noted
-- at death, is its genetic full size, 1.0 for her, and the new animal's own originalSize its starting size). While a
-- row is given the hooked animal has that size, smaller too (an unborn calf, 0.18, was butchered as 0.6: 36 Veal);
-- then its display size and originalSize again (setSizeForced sets originalSize to the size it replaces). Returns
-- the undo, or nil.
function F.trueSize(carcass)
    if not (carcass and instanceof(carcass, "IsoAnimal") and carcass:isOnHook()) then return nil end
    local data, modData = carcass:getData(), carcass:getModData()
    local real = modData and (modData["originalSize"] or modData["animalSize"])
    local shown, original = data:getSize(), data:getOriginalSize()
    if not real or math.abs(real - shown) < 0.001 then return nil end
    data:setSizeForced(real)
    return function()
        data:setSizeForced(original)
        data:setSizeForced(shown)
    end
end

-- One line in the console for each carcass butchered (its first row): what vanilla's butchering reads off it, its
-- size and whether it was marked pregnant (vanilla leaves her young dead beside her then). Changes nothing.
local logged = setmetatable({}, { __mode = "k" })
function F.butcherLine(carcass, fromGround)
    local modData = carcass:getModData()
    local onHook = instanceof(carcass, "IsoAnimal") and carcass:isOnHook()
    return string.format("[TPFM] butchering %s %s on the %s: size %.3f (vanilla reads %.3f), meat gene %.3f, "
        .. "wasPregnant %s, pregnancyTime %s, babiesNbr %s", tostring(modData["AnimalType"]), tostring(modData["AnimalBreed"]),
        onHook and "hook" or (fromGround and "ground" or "ground (no hook for it)"), modData["originalSize"] or modData["animalSize"] or -1,
        carcass:getAnimalSize(), modData["meatRatio"] or -1, tostring(modData["wasPregnant"]),
        tostring(modData["pregnancyTime"]), tostring(modData["babiesNbr"]))
end

local rowFactor, rowWeight = 1, 1
Wrap.method("ButcheringUtil", "addAnimalPart", function(vanilla, part, player, carcass, fromGround)
    if carcass and not logged[carcass] then
        logged[carcass] = true
        local ok, line = pcall(F.butcherLine, carcass, fromGround)
        if ok then print(line) end
    end
    F.keepGroundHide(carcass, fromGround)
    local shown = F.trueSize(carcass)
    local row = F.knifeRow(part, player, carcass)
    rowFactor, rowWeight = F.butcherFactor(carcass), F.butcherWeight(carcass)
    local before = player and player:getInventory() and player:getInventory():getItems():size() or 0
    local ok, text = pcall(vanilla, row, player, carcass, fromGround)
    if shown then shown() end
    local inventory = player and player:getInventory()
    if ok and row ~= part and inventory then
        print(string.format("[TPFM]   %s: base %g-%g, given as %.1f-%.1f, %d items", tostring(part.item), part.minNb,
            part.maxNb or part.minNb, row.minNb, row.maxNb, inventory:getItems():size() - before))
    end
    rowFactor, rowWeight = 1, 1
    if not ok then error(text, 0) end
    F.dropOverflow(player, before)
    return text
end)
Wrap.method("ButcheringUtil", "modifyMeat", function(vanilla, item, ...)
    local text = vanilla(item, ...)
    F.richerCut(item, rowFactor, rowWeight)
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

-- Lambs and piglets are butchered on the ground only (user, 2026-12-15): vanilla has no hanging pose for their
-- skeletons, so on the Butchering Hook (allowed from 0.4.104 to 0.4.157) they stood and walked in the air. The hook
-- refuses them again (vanilla's: no hook flag on their avatar). One already hanging in a save keeps the calf's placing
-- fields, so it reloads and comes off the hook as before.
F.HOOK_YOUNG = { "lamb", "piglet" }
function F.applyYoungHook()
    if not AnimalAvatarDefinition or not AnimalAvatarDefinition.cowcalf then return end
    local calf = AnimalAvatarDefinition.cowcalf
    for _, name in ipairs(F.HOOK_YOUNG) do
        local avatar = AnimalAvatarDefinition[name]
        if avatar then
            for _, field in ipairs({ "butcherHookZoom", "butcherHookXoffset", "butcherHookYoffset", "animalPositionSize",
                "animalPositionX", "animalPositionY", "animalPositionZ" }) do
                avatar[field] = avatar[field] or calf[field]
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
