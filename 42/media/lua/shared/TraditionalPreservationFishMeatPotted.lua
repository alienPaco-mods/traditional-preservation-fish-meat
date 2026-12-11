-- Traditional Preservation (Fish & Meat): Potted Meat (ROADMAP §7, phase 4). Kavurma, meso u masti and confit in
-- English: cuts salted and cooked slowly in their own juices, packed into a clay jar or pot and sealed under fat.
-- A pot takes a cut and salt (Salt Meat for Potting), and up to three more cuts (Add Meat to the Pot: hand crafts
-- can't take a varying count); cooked on any stove or fire it can burn. Packed with a block of fat (or 0.5 L of melted
-- fat, the same block) it gives a Crock of Potted Meat of a portion a cut, which is eaten from as
-- Dairy's Jar of Yogurt is: vanilla's Eat, Eat Half and Eat Quarter take portions, and the last bite gives the
-- jar or pot back.
require "TraditionalPreservationFishMeat/Common"
TraditionalPreservationFishMeat = TraditionalPreservationFishMeat or {}
local F = TraditionalPreservationFishMeat
local Portions = require "TraditionalPreservationCore/Portions"
local Recipes = require "TraditionalPreservationCore/Recipes"
local Action = require "TraditionalPreservationCore/Action"
local PlaceKeeping = require "TraditionalPreservationCore/PlaceKeeping"

-- Pork joins the Salting Tub's cuts here: kept under fat and out of the sun, its own fat doesn't go rancid.
-- Chicken, turkey and rabbit too: kept alive and eaten fresh, they were rarely salted or dried,
-- but potted under fat (potted rabbit and chicken, rillettes de lapin, Gascon confit). A whole bird is cut first
-- (vanilla's Cut Chicken and Cut Turkey). Their food is vanilla's (new Rabbit Meat 150 calories, F.RABBIT_MEAT_FOOD); mixed pots are fine.
F.POTTED_GAME = { "Base.Chicken", "Base.ChickenWings", "Base.ChickenFillet", "Base.TurkeyLegs", "Base.TurkeyWings",
    "Base.TurkeyFillet", "Base.Rabbitmeat" }
F.POTTED_CUTS = {
    ["Base.Beef"] = true, ["Base.Steak"] = true, ["Base.MuttonChop"] = true, ["Base.Venison"] = true,
    ["Base.Pork"] = true, ["Base.PorkChop"] = true,
    ["TraditionalPreservationFishMeat.Veal"] = true, ["TraditionalPreservationFishMeat.LambChop"] = true,
}
for _, cut in ipairs(F.POTTED_GAME) do F.POTTED_CUTS[cut] = true end
F.POTTED_FATS = { ["Base.Lard"] = true, ["TraditionalPreservationFishMeat.Tallow"] = true }
-- Dairy's Clarified Butter seals a pot too (potted shrimp and potted beef were kept under it). The recipe takes it only
-- when Dairy is on: its line is widened at load (F.applyPottedButter), as a script naming a missing item would break.
F.CLARIFIED_BUTTER = "TraditionalPreservationDairy.ClarifiedButter"
F.POTTED_FATS[F.CLARIFIED_BUTTER] = true
F.POTTED_FAT_RECIPE = "TraditionalPreservationFishMeat.PackPottedMeat"
F.SALTED_MEAT_POTS = {
    ["TraditionalPreservationFishMeat.PotOfSaltedMeat"] = true,
    ["TraditionalPreservationFishMeat.PotForgedSaltedMeat"] = true,
}
-- The empty pot each is, for its weight.
F.SALTED_MEAT_POT_VESSELS = {
    ["TraditionalPreservationFishMeat.PotOfSaltedMeat"] = "Base.Pot",
    ["TraditionalPreservationFishMeat.PotForgedSaltedMeat"] = "Base.PotForged",
}
-- A block of fat covers POTTED_MAX cuts, about 1 fat to 3 or 4 meat by weight with what the meat gives itself.
-- A clay jar (2.5 L) holds about that much. A smaller batch takes its share of the block; the rest is used up sealing.
F.POTTED_MAX = 4
-- A full block's food, for the melted fat, which has none of its own (vanilla Lard's and our Tallow's; hunger as
-- the engine keeps it, -24 in the script).
F.FAT_BLOCK = { hunger = -0.24, calories = 4095, carbohydrates = 0, lipids = 454, proteins = 0 }
F.FAT_BLOCK_WEIGHT = 0.3
-- Meat loses about a third of its weight in the pot; its food stays.
F.POTTED_WEIGHT = 0.67
-- The vessels, with the icon and model index each gives the crock (IconsForTexture, WorldStaticModelsByIndex).
-- A Ceramic Pot shares vanilla's unglazed jar icon, so it looks like one.
F.POTTED_VESSELS = { ["Base.ClayJar"] = 0, ["Base.ClayJarGlazed"] = 1, ["Base.ClayPot"] = 0 }
F.POTTED_XP = 3                 -- Cooking, per cut packed
-- Under this many portions a crock counts as eaten out (the engine keeps hunger as a 32-bit float).
F.POTTED_EMPTY = 0.05
-- Scoop Out a Portion (user, 2026-12-10: a pot of Prime rabbit is 10,000 kcal, a quarter of it too much at once): this
-- much of the crock's food, kcal, a portion for a stew or a stir fry, or eaten as it is. The last is what is left.
F.POTTED_PORTION_KCAL = 500

local foodOf = F.foodOf

local function addFood(total, food)
    for key, amount in pairs(food) do total[key] = (total[key] or 0) + amount end
end


-- A pot of salted meat keeps its batch in modData tpfmPotted: { portions = cuts in, food = all of it, weight = all of
-- it }. Packing seals it under fat (F.sealPotted): each cut takes a quarter block of the fat's food (what a part-used
-- block has left, if less).

-- A new batch, no cuts yet.
function F.newPottedBatch()
    return { portions = 0, food = {}, weight = 0 }
end

-- Adds a cut (a food item) to a batch.
function F.addPottedCut(batch, cut)
    addFood(batch.food, foodOf(cut))
    batch.weight = batch.weight + cut:getActualWeight() * F.POTTED_WEIGHT
    batch.portions = batch.portions + 1
end

-- A batch sealed under the fat: a copy with each cut's quarter block of it added. fat: a block (a food item, maybe
-- part-used), or nil for 0.5 L of melted fat, a whole block.
function F.sealPotted(batch, fat)
    local sealed = { portions = batch.portions, food = {}, weight = batch.weight }
    addFood(sealed.food, batch.food)
    local food, left = F.FAT_BLOCK, 1
    if fat then
        left = math.max(0, math.min(fat:getHungChange() / F.FAT_BLOCK.hunger, 1))
        if left > 0 then food = foodOf(fat, 1 / left) end
    end
    local blocks = math.min(batch.portions / F.POTTED_MAX, left)
    for key, amount in pairs(food) do sealed.food[key] = (sealed.food[key] or 0) + amount * blocks end
    sealed.weight = sealed.weight + F.FAT_BLOCK_WEIGHT * blocks
    return sealed
end

-- One portion's food and weight in a batch.
function F.pottedPortion(batch)
    local portion = {}
    for key, amount in pairs(batch.food) do portion[key] = amount / batch.portions end
    return portion, batch.weight / batch.portions
end

-- The pot takes the batch's food (it can't be eaten, but its food shows what the crock will hold) and weighs the empty
-- pot and the batch: a food's weight follows its food unless it has its own, and four of a big beast's cuts weighed a
-- pot 97 (user, 2026-12-21).
local function setPot(pot, batch)
    pot:getModData().tpfmPotted = batch
    Portions.set(pot, (F.pottedPortion(batch)), batch.portions, batch.portions)
    Portions.weigh(pot, 1, F.SALTED_MEAT_POT_VESSELS[pot:getFullType()] or "Base.Pot", batch.weight)
end

-- A pot made before 0.4.132 weighed by its food: weighed again when it is looked at (F.keepFrozen).
function F.reweighPot(pot)
    local batch = F.SALTED_MEAT_POTS[pot:getFullType()] and pot:getModData().tpfmPotted
    if batch and not pot:isCustomWeight() then
        Portions.weigh(pot, 1, F.SALTED_MEAT_POT_VESSELS[pot:getFullType()] or "Base.Pot", batch.weight or 0)
    end
end

local consumed = Recipes.consumed

local function createdPots(craftRecipeData)
    return Recipes.created(craftRecipeData, F.SALTED_MEAT_POTS)
end

-- OnCreate of Salt Meat for Potting: a new batch of one cut.
function F.onSaltMeatForPotting(craftRecipeData)
    local batch = F.newPottedBatch()
    for _, cut in ipairs(consumed(craftRecipeData, F.POTTED_CUTS)) do F.addPottedCut(batch, cut) end
    for _, pot in ipairs(createdPots(craftRecipeData)) do setPot(pot, batch) end
end

-- OnTest of Add Meat to the Pot: an uncooked pot with room for another cut.
function F.canAddPottedCut(item)
    if not F.SALTED_MEAT_POTS[item:getFullType()] then return true end
    local batch = item:getModData().tpfmPotted
    return batch ~= nil and batch.portions < F.POTTED_MAX and not item:isCooked() and not item:isBurnt()
end

-- OnCreate of Add Meat to the Pot: the pot comes back as itself (sameItem) with the cut added.
function F.onAddPottedCut(craftRecipeData)
    local pot = consumed(craftRecipeData, F.SALTED_MEAT_POTS)[1]
    local batch = pot and pot:getModData().tpfmPotted
    if not batch then return end
    for _, cut in ipairs(consumed(craftRecipeData, F.POTTED_CUTS)) do F.addPottedCut(batch, cut) end
    for _, made in ipairs(createdPots(craftRecipeData)) do
        made:setAge(pot:getAge())
        made:setCondition(pot:getCondition())
        setPot(made, batch)
    end
end

-- OnTest of Pack Potted Meat: the recipe's cooked-food flag lets burnt food through, and burnt meat packs nothing.
function F.canPackPotted(item)
    if not F.SALTED_MEAT_POTS[item:getFullType()] then return true end
    return not item:isBurnt() and item:getModData().tpfmPotted ~= nil
end

-- The portions left in a Crock of Potted Meat.
function F.crockPortions(crock)
    local portion = crock:getModData().tpfmPortion
    if not portion or portion.hunger == 0 then return 0 end
    return crock:getHungChange() / portion.hunger
end

-- The crock's plain name (it eats like any food, so no portion count), and the weight of the vessel and what is left in it.
function F.labelCrock(crock)
    local crockModData = crock:getModData()
    crock:setName(getItemNameFromFullType(F.CROCK))
    crock:setCustomName(false)
    Portions.weigh(crock, F.crockPortions(crock), crockModData.tpfmVessel or "Base.ClayJar", crockModData.tpfmPortionWeight or 0)
end

-- A new crock: the pot's batch in the vessel (a full type).
function F.fillCrock(crock, batch, vessel)
    local crockModData = crock:getModData()
    crockModData.tpfmVessel = vessel
    crockModData.tpfmPortion, crockModData.tpfmPortionWeight = F.pottedPortion(batch)
    crock:setModelIndex(F.POTTED_VESSELS[vessel] or 0)
    Portions.set(crock, crockModData.tpfmPortion, batch.portions, batch.portions)
    crock:setAge(0)
    F.labelCrock(crock)
end

-- OnCreate of Pack Potted Meat and Pack Potted Meat in Melted Fat: the crock from the cooked pot's batch sealed under
-- the fat that went in (none: the melted fat's whole block), and the vessel.
function F.onPackPotted(craftRecipeData, character)
    character = character or craftRecipeData:getCharacter()
    local used = craftRecipeData:getAllConsumedItems()
    local batch, vessel, fat
    for i = 0, used:size() - 1 do
        local item = used:get(i)
        local fullType = item:getFullType()
        if F.SALTED_MEAT_POTS[fullType] then batch = item:getModData().tpfmPotted end
        if F.POTTED_VESSELS[fullType] then vessel = fullType end
        if F.POTTED_FATS[fullType] then fat = item end
    end
    if not batch then return end
    batch = F.sealPotted(batch, fat)
    local created = craftRecipeData:getAllCreatedItems()
    for i = 0, created:size() - 1 do
        local crock = created:get(i)
        if crock:getFullType() == F.CROCK then F.fillCrock(crock, batch, vessel or "Base.ClayJar") end
    end
    if character then Action.addXp(character, { "Cooking", F.POTTED_XP * batch.portions }) end
end

-- A crock with no batch of its own (the debug Item List, loot, another mod) holds what its script gives: one
-- portion, in a plain Ceramic Jar. That is written down the first time it is eaten, so it eats and labels as a packed
-- one; without it the portions left read 0 and the first bite threw the rest away.
function F.adoptCrock(crock)
    local crockModData = crock:getModData()
    if crockModData.tpfmPortion then return end
    crockModData.tpfmVessel = crockModData.tpfmVessel or "Base.ClayJar"
    crockModData.tpfmPortion = foodOf(crock)
    local empty = ScriptManager.instance:getItem(crockModData.tpfmVessel)
    crockModData.tpfmPortionWeight = math.max(crock:getActualWeight() - (empty and empty:getActualWeight() or 0), 0)
end

-- After any eat: an emptied crock goes back to its container as its jar or pot; one with meat left is weighed again.
-- Returns the empty vessel, if any.
function F.afterCrockUse(crock, container)
    return Portions.used(crock, container, function() return F.crockPortions(crock) >= F.POTTED_EMPTY end,
        crock:getModData().tpfmVessel or "Base.ClayJar", F.labelCrock)
end

-- Scoops a Potted Meat portion out of a crock (character's work): F.POTTED_PORTION_KCAL of its food, the last scoop
-- what is left, with its share of the meat's weight, as stale or rotten as the crock. The first scoop opens the crock
-- (as a first portion eaten does); the last gives the vessel back. Returns the portion, or nil from an empty crock.
function F.scoopPotted(character, crock)
    F.adoptCrock(crock)
    F.keepCrock(crock)
    local portions, calories = F.crockPortions(crock), crock:getCalories()
    if portions < F.POTTED_EMPTY or calories <= 0 then return nil end
    local share = math.min(F.POTTED_PORTION_KCAL / calories, 1)
    if portions * (1 - share) < F.POTTED_EMPTY then share = 1 end
    local crockModData = crock:getModData()
    local portion = character:getInventory():AddItem(F.POTTED_SCOOP)
    Portions.set(portion, F.foodOf(crock, share), 1, 1)
    portion:setActualWeight(math.max((crockModData.tpfmPortionWeight or 0) * portions * share, 0.01))
    portion:setCustomWeight(true)
    if crock:isRotten() then
        portion:setAge(portion:getOffAgeMax())
    elseif crock:getAge() >= crock:getOffAge() then
        portion:setAge(portion:getOffAge())
    end
    crock:multiplyFoodValues(1 - share)
    F.openCrock(crock)
    F.afterCrockUse(crock, crock:getContainer())
    return portion
end

-- Keeping by place (4c), on TP Core's PlaceKeeping. The crock's script days (60 fresh, 90 to rotten) are a cellar's,
-- so a day at the cellar's 15 C counts as a day of age; a fridge (4 C) or a cold month counts half (120 / 180), a warm
-- room up to 60/14 (14 / 21 at 25 C and up); a room goes by the season's mean. Modern advice is under 4 C and about
-- three months; the cold figure follows cellar practice. The crock's clock is modData tpfmKeep on the mod's potted
-- ledger. Frozen (realism pass) it keeps as in a freezer: from 0.5 at 4 C down to nothing at -2 C.
F.POTTED_AGE_CURVE = { { -2, 0 }, { 4, 0.5 }, { 15, 1 }, { 25, 60 / 14 } }
-- The first portion taken lets air under the fat: a third of the keeping left goes, once.
F.POTTED_OPENED_LOSS = 1 / 3
F.POTTED_LEDGER_KEY = "TraditionalPreservationFishMeatPotted"

-- The sandbox's "Potted Meat keeps by place"; off, a crock keeps its script days anywhere, as plain food.
function F.pottedByPlace()
    return F.optionOn("PottedByPlace")
end

F.POTTED = PlaceKeeping.new({
    process = "potted", curve = F.POTTED_AGE_CURVE, ledgerKey = F.POTTED_LEDGER_KEY, modDataKey = "tpfmKeep",
    enabled = F.pottedByPlace,
})
F.POTTED_AGEING = F.POTTED.ageing
F.newPottedLedger = F.POTTED.newLedger
F.pottedLedger = F.POTTED.ledger
F.recordPotted = F.POTTED.recordWeather
F.pottedRate = F.POTTED.rate

-- Brings a crock's age up to now at the place it was seen in last, and counts from where it is now (place, or
-- where the crock is). The first look starts its clock. Returns its tpfmKeep, or nil with keeping by place off.
function F.keepCrock(crock, now, place, ledger)
    return F.POTTED.keep(crock, now, place, ledger)
end

-- The first portion taken: a third of what the crock has left until stale (or, stale already, until rotten) goes.
function F.openCrock(crock)
    local crockModData = crock:getModData()
    if crockModData.tpfmOpened then return end
    crockModData.tpfmOpened = true
    local keep = F.keepCrock(crock)
    if not keep then return end
    local age = crock:getAge()
    local limit = age < crock:getOffAge() and crock:getOffAge() or crock:getOffAgeMax()
    keep.fluidAge.age = keep.fluidAge.age + math.max(limit - age, 0) * F.POTTED_OPENED_LOSS * 24
    crock:setAge(keep.base + keep.fluidAge.age / 24)
end

-- Eaten through vanilla's eat action (TP Core's Portions, the one wrap of it, which Dairy's jar uses too): the crock's
-- keeping is brought up to now first; a first portion taken opens it; then it is weighed again or gives its vessel back.
Portions.onEat(F.CROCK, function(crock)
    F.adoptCrock(crock)
    local before = F.crockPortions(crock)
    F.keepCrock(crock)
    return before
end, function(crock, container, before)
    if F.crockPortions(crock) < before then F.openCrock(crock) end
    F.afterCrockUse(crock, container)
end)

-- Puts Dairy's Clarified Butter on Pack Potted Meat's fat line when Dairy is on. Returns the lines changed.
function F.applyPottedButter()
    if not getScriptManager():FindItem(F.CLARIFIED_BUTTER) then return 0 end
    return Recipes.addItems(F.POTTED_FAT_RECIPE, { ["Base.Lard"] = { F.CLARIFIED_BUTTER } }, "TPFM")
end

-- Before the game builds each recipe's item filter (TP Core's Recipes).
Events.OnInitWorld.Add(F.applyPottedButter)
