-- Traditional Preservation (Fish & Meat): fat. Vanilla butchering gives no fat and Lard is loot only, so pigs,
-- cattle and sheep get a fat row in vanilla's butchering parts tables, and the recipes in
-- TraditionalPreservationFishMeat_Meat.txt render it. Raw fat is an item; over heat it becomes a fluid, Lard (Melted)
-- or Tallow (Melted), and that is strained to a block and its Cracklings. Two pieces cook in a pot (which can burn)
-- and are poured off as a pot of melted fat; TP Core's Stone Hearth melts many pieces at once in its cauldron.
require "Definitions/animal/AnimalPartsDefinitions"
local CauldronFluid = require "TraditionalPreservationCore/CauldronFluid"
local FluidAgeing = require "TraditionalPreservationCore/FluidAgeing"
require "TraditionalPreservationFishMeat/Common"

TraditionalPreservationFishMeat = TraditionalPreservationFishMeat or {}
local F = TraditionalPreservationFishMeat

-- The row each breed gets (keys of AnimalPartsDefinitions.animals, type and breed): beef and lard breeds carry more fat
-- than dairy, bacon and wool ones; a piglet or a lamb about one piece of kidney fat; calves and deer are too lean.
-- minNb and maxNb are base numbers as vanilla's are: ButcheringUtil.addAnimalPart multiplies them by the animal's
-- size and meat ratio, by 2.8 on a Butchering Hook or 0.6 on the ground, raises the maximum with Butchering
-- skill, halves roadkill and cuts an old carcass, and never gives less than one. Two pieces render to one block,
-- so an Angus on the Hook gives about 20 Beef Suet, 10 Tallow; a Large Black about 15 Pork Fat, 7 Lard.
F.FAT_ROWS = {
    { item = "TraditionalPreservationFishMeat.BeefSuet", minNb = 8, maxNb = 11, animals = { "cowangus", "bullangus" } },
    { item = "TraditionalPreservationFishMeat.BeefSuet", minNb = 6, maxNb = 8, animals = { "cowsimmental", "bullsimmental" } },
    { item = "TraditionalPreservationFishMeat.BeefSuet", minNb = 3, maxNb = 5, animals = { "cowholstein", "bullholstein" } },
    { item = "TraditionalPreservationFishMeat.PorkFat", minNb = 5, maxNb = 7, animals = { "sowlargeblack", "boarlargeblack" } },
    { item = "TraditionalPreservationFishMeat.PorkFat", minNb = 3, maxNb = 4, animals = { "sowlandrace", "boarlandrace" } },
    { item = "TraditionalPreservationFishMeat.MuttonFat", minNb = 2, maxNb = 3, animals = { "ewesuffolk", "ramsuffolk" } },
    { item = "TraditionalPreservationFishMeat.MuttonFat", minNb = 1, maxNb = 2,
        animals = { "ewerambouillet", "ramrambouillet", "ewefriesian", "ramfriesian" } },
    { item = "TraditionalPreservationFishMeat.PorkFat", minNb = 0.5, maxNb = 0.5, animals = { "pigletlandrace", "pigletlargeblack" } },
    { item = "TraditionalPreservationFishMeat.MuttonFat", minNb = 0.5, maxNb = 0.5,
        animals = { "lambsuffolk", "lambrambouillet", "lambfriesian" } },
}

-- The pots of raw or rendered fat.
F.FAT_POTS = {
    ["TraditionalPreservationFishMeat.PotOfPorkFat"] = true,
    ["TraditionalPreservationFishMeat.PotForgedPorkFat"] = true,
    ["TraditionalPreservationFishMeat.PotOfSuet"] = true,
    ["TraditionalPreservationFishMeat.PotForgedSuet"] = true,
}

-- Fat in the Stone Hearth's cauldron. The cauldron holds fluids, so a piece of raw fat goes in as FAT_PIECE_ML of its raw
-- fluid (never rename a fluid once the mod is out: saves hold the names). Kept steaming for FAT_RENDER_HOURS it
-- melts (CauldronFluid.turnsHot), and 0.5 L of the melted fat strains to a block and its Cracklings (Strain Lard, Strain
-- Tallow), so two pieces make a block here as they do in a pot. Raw fat stays in the cauldron (CauldronFluid.staysIn) and
-- goes rancid there when its oldest piece would have rotted (CauldronFluid.goesOff); melted fat keeps, as Lard does.
F.FAT_PIECE_ML = 250
F.FAT_RENDER_HOURS = 1
F.RANCID_FAT = "RancidFat"
F.CAULDRON_FATS = {
    {
        raw = "RawPorkFat", melted = "MeltedLard", name = "PorkFat",
        items = { ["TraditionalPreservationFishMeat.PorkFat"] = true },
    },
    {
        raw = "RawSuet", melted = "MeltedTallow", name = "Suet",
        items = { ["TraditionalPreservationFishMeat.BeefSuet"] = true, ["TraditionalPreservationFishMeat.MuttonFat"] = true },
    },
}
for _, fat in ipairs(F.CAULDRON_FATS) do
    CauldronFluid.turnsHot(fat.raw, fat.melted, F.FAT_RENDER_HOURS)
    CauldronFluid.goesOff(fat.raw, F.RANCID_FAT)
    CauldronFluid.staysIn(fat.raw)
end
CauldronFluid.staysIn(F.RANCID_FAT)

-- How many pieces of a raw fat the cauldron has room for now: none if it holds anything else (TP Core's).
function F.cauldronFatRoom(cauldron, raw)
    return CauldronFluid.pieceRoom(cauldron, raw, F.FAT_PIECE_ML)
end

-- Puts pieces of raw fat in the cauldron, as many as fit. hoursLeft has, for each piece, the hours until it would
-- have rotted. Returns how many went in.
function F.putFatInCauldron(cauldron, raw, hoursLeft, now)
    return CauldronFluid.putPieces(cauldron, raw, F.FAT_PIECE_ML, hoursLeft, now)
end

-- Hours until a piece of raw fat is rotten. Its age runs at vanilla's Food Spoilage speed, so the days it has left
-- are that many days only at Normal (Very Slow fat went rancid in the cauldron 2.5 times early).
function F.fatHoursLeft(item)
    return (item:getOffAgeMax() - item:getAge()) * 24 / FluidAgeing.foodRotSpeed()
end

-- Each raw fat once, in FAT_ROWS' order (several breeds give the same fat).
function F.fatItems()
    local items, seen = {}, {}
    for _, row in ipairs(F.FAT_ROWS) do
        if not seen[row.item] then
            seen[row.item] = true
            table.insert(items, row.item)
        end
    end
    return items
end

-- Puts the fat rows into vanilla's parts tables, or takes them out again when the sandbox turns butchering fat
-- off. Each breed has its own table (F.ownParts), given its row once however often this runs. An animal vanilla no
-- longer has is skipped.
function F.applyFatRows(enabled)
    for _, row in ipairs(F.FAT_ROWS) do F.setPartRow(row.item, row.minNb, row.maxNb, row.animals, enabled == true) end
end

-- Whether the sandbox lets butchering give fat. On unless the option says otherwise.
function F.fatEnabled()
    return F.optionOn("ButcheringFat")
end

-- OnTest of Pour Off Lard and Pour Off Tallow: the recipe's cooked-food flag lets burnt food through, and burnt
-- fat gives nothing.
function F.canPourOff(item)
    if not F.FAT_POTS[item:getFullType()] then return true end
    return not item:isBurnt()
end

-- OnCreate of Pour Off Lard and Pour Off Tallow: the pot comes back holding the two pieces' melted fat, hot.
F.POT_FAT_ML = 2 * F.FAT_PIECE_ML

local function fillWith(craftRecipeData, fluid)
    local created = craftRecipeData:getAllCreatedItems()
    for i = 0, created:size() - 1 do
        local container = created:get(i):getFluidContainer()
        if container then
            container:addFluid(fluid, F.POT_FAT_ML / 1000)
            created:get(i):setItemHeat(CauldronFluid.itemHeat(CauldronFluid.HOT_C))
        end
    end
end

function F.onPourOffLard(craftRecipeData)
    fillWith(craftRecipeData, F.CAULDRON_FATS[1].melted)
end

function F.onPourOffTallow(craftRecipeData)
    fillWith(craftRecipeData, F.CAULDRON_FATS[2].melted)
end

-- OnTest of Scrape Out Burnt Fat: only a burnt pot, of fat or of Potted Meat's meat in fat.
function F.canScrape(item)
    local fullType = item:getFullType()
    if not F.FAT_POTS[fullType] and not F.SALTED_MEAT_POTS[fullType] then return true end
    return item:isBurnt()
end

Events.OnInitGlobalModData.Add(function() F.applyFatRows(F.fatEnabled()) end)
