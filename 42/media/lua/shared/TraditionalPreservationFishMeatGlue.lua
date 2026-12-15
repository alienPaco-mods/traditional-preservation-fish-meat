-- Traditional Preservation (Fish & Meat): glue (user, 2026-12-14; mock WIP/TPCore/art/bone_glue_mock.png).
-- Fish glue: fish heads simmered into a liquor, cooked down and strained into an empty bottle as vanilla's Glue, which
-- gives its bottle back once used up (TP Core's Container). It stays liquid, so it needs no drying.
-- Bone glue: bones degreased first (Make Bone Broth boils them) and smashed into pieces, simmered three hours into a
-- liquor, poured out as Glue Jelly, dried on TP Core's Drying Cloth into Glue Cakes that keep, and a cake softened in
-- water to use: Softened Glue, which every recipe that takes vanilla's Glue takes too, and which goes off in 3 days.
require "TraditionalPreservationFishMeat"
local F = TraditionalPreservationFishMeat
local Container = require "TraditionalPreservationCore/Container"
local CauldronFluid = require "TraditionalPreservationCore/CauldronFluid"
local DryingCloth = require "TraditionalPreservationCore/DryingCloth"
local Recipes = require "TraditionalPreservationCore/Recipes"
local Tiles = require "TraditionalPreservationFishMeat/Tiles"

local GLUE_LIQUORS = {
    [F.FISH_GLUE_LIQUOR] = true, [F.FISH_GLUE_LIQUOR_FORGED] = true,
    [F.BONE_GLUE_LIQUOR] = true, [F.BONE_GLUE_LIQUOR_FORGED] = true,
}

-- Glue Jelly dries on the cloth in GLUE_DRY_HOURS at full speed: full from 10 to 20 C, half at 5, nothing at 0 or
-- below; slower above 20 C, melting past GLUE_KILL_C. Wet, it goes off at GLUE_KEEP_HOURS old (its 4 days: the jelly's
-- DaysTotallyRotten). On the cloth its hours count by how wet it still is, squared, as Yeast's cakes do: a sheet that
-- has skinned over keeps (5 days at full speed spend about 40 of the 96, 7 by a banked fire about 60).
F.GLUE_DRY_HOURS = 120
F.GLUE_DRY_CURVE = { { 0, 0 }, { 5, 0.5 }, { 10, 1 }, { 20, 1 }, { 25, 0.6 }, { 30, 0.3 } }
F.GLUE_KILL_C = 30
F.GLUE_KEEP_HOURS = 96
F.GLUE_ROOM = 10   -- a pot's sheets take a fifth of the cloth's room, as a batch of yeast cakes does
-- Softened Glue goes off this many hours after it was softened (its modData.softenedAt, world hours).
F.SOFTENED_GLUE_HOURS = 72

-- The glue recipes' test: a pot of liquor not burnt (the recipe's IsCookedFoodItem asks the cooking), a bottle empty,
-- a container of liquor from the cauldron.
function F.glueLiquorReady(item)
    if GLUE_LIQUORS[item:getFullType()] then return not item:isBurnt() end
    local fluid = item:getFluidContainer()
    if fluid == nil or fluid:isEmpty() then return true end
    -- A container of the cauldron's liquor (Bottle Fish Glue, Pour Out Glue Jelly from a container).
    local inside = Container.fluidIn(fluid)
    return inside == "FishGlueLiquor" or inside == "BoneGlueLiquor"
end

-- Strain Fish Glue's OnCreate: the Glue notes the bottle it was strained into, which comes back empty once the glue is
-- used up in a hand craft (TP Core's Container). Looted Glue gives nothing back.
function F.onCreateFishGlue(craftRecipeData)
    Container.note(craftRecipeData, "Base.Glue")
end
Container.giveBackWhenUsedUp("Base.Glue")

-- Make Bone Glue Liquor's test: only degreased bone, boiled for broth first (fat spoils glue).
function F.boneForGlue(item)
    if not F.STOCK_BONES[item:getFullType()] then return true end
    return item:getModData().boiled == true
end

-- Soften Glue Cake's OnCreate: the softened glue remembers when, and goes off SOFTENED_GLUE_HOURS later.
function F.onCreateSoftenedGlue(craftRecipeData)
    local created = craftRecipeData:getAllCreatedItems()
    for i = 0, created:size() - 1 do
        local glue = created:get(i)
        if glue:getFullType() == F.SOFTENED_GLUE then glue:getModData().softenedAt = getGameTime():getWorldAgeHours() end
    end
end

-- Whether a Softened Glue has gone off by now.
function F.softenedGlueOff(glue, now)
    local softenedAt = glue:getModData().softenedAt
    return softenedAt ~= nil and (now or getGameTime():getWorldAgeHours()) - softenedAt >= F.SOFTENED_GLUE_HOURS
end

-- Glue Jelly on the cloth: its age in hours when laid and the last look go with the lot.
F.GLUE_ON_CLOTH = DryingCloth.register({
    name = "boneGlue", title = "IGUI_TraditionalPreservationFishMeat_GlueTitle", types = { [F.GLUE_JELLY] = true },
    room = F.GLUE_ROOM, perLot = 1, hours = F.GLUE_DRY_HOURS, curve = F.GLUE_DRY_CURVE, killAbove = F.GLUE_KILL_C,
    sprite = function(spot, state)
        return F.spriteName(Tiles.FIRST_GLUE + Tiles.GLUE_STATES[state] * DryingCloth.SPOTS + spot)
    end,
    layable = function(item) return item:isRotten() and "IGUI_TraditionalPreservationFishMeat_GlueJellyRotten" or nil end,
    history = true,   -- a long stretch away replays hour by hour: dried or gone off, whichever came first
    lay = function(items, now) return { kept = items[1]:getAge() * 24, seen = now } end,
    -- Its kept hours (lot.data.kept) grow by the stretch since the last look times the mean of its wetness squared over
    -- the stretch (from the wetness at its start to its end), so one long catch-up counts as many short looks. Past
    -- GLUE_KEEP_HOURS it goes off: the share of the stretch at which it turned.
    goesOff = function(lot, now)
        local data = lot.data
        if not data or not data.kept then return nil end
        local seen = data.seen or now
        data.seen = now
        local dryWas = data.dryWas or 0
        local dryNow = lot.dry and lot.dry.age or dryWas
        data.dryWas = dryNow
        local wasWet = 1 - math.min(dryWas / F.GLUE_DRY_HOURS, 1)
        local nowWet = 1 - math.min(dryNow / F.GLUE_DRY_HOURS, 1)
        local before = data.kept
        data.kept = before + math.max(now - seen, 0) * (wasWet * wasWet + wasWet * nowWet + nowWet * nowWet) / 3
        if data.kept < F.GLUE_KEEP_HOURS then return nil end
        if before >= F.GLUE_KEEP_HOURS then return 0 end
        return (F.GLUE_KEEP_HOURS - before) / (data.kept - before)
    end,
    -- At today's pace, when the lot would go off on the cloth: its wetness falls in a straight line to dry over
    -- hoursToDry, so its kept hours grow by the integral of the wetness squared. Nil if it dries first.
    keepsFor = function(lot, hoursToDry)
        local data = lot.data
        if not data or not data.kept then return nil end
        local left = F.GLUE_KEEP_HOURS - data.kept
        if left <= 0 then return 0 end
        local wet = 1 - math.min((lot.dry and lot.dry.age or 0) / F.GLUE_DRY_HOURS, 1)
        if wet <= 0 then return nil end
        if not hoursToDry then return left / (wet * wet) end
        local spent = hoursToDry * wet * wet / 3
        if spent <= left then return nil end
        return hoursToDry * (1 - (1 - 3 * left / (wet * wet * hoursToDry)) ^ (1 / 3))
    end,
    give = function(lot, inventory, state)
        if state == "dry" then
            inventory:AddItem(F.GLUE_CAKE)
        elseif state == "wet" then
            local jelly = inventory:AddItem(F.GLUE_JELLY)
            if jelly and lot.data and lot.data.kept then jelly:setAge(lot.data.kept / 24) end
        end
    end,
})

-- Glue liquor in the Stone Hearth's cauldron, the pot recipes' batch (user, 2026-12-14): a cauldron holding only water
-- takes the makings for all of it at the pots' ratio, a piece to pieceMl of water (12 Bone Pieces or 6 Fish Heads to a
-- pot's 1.5 L), and becomes raw liquor, which stays in. Kept steaming for the pots' hours it is the liquor (Fresh), filled
-- into containers 1.5 L at a time for Pour Out Glue Jelly or Bottle Fish Glue. Either goes off as a pot of it does:
-- the raw at 4 days (or when its oldest head would have rotted), the liquor 4 days after it turned. Up to the full 60 L.
F.SPOILED_GLUE_LIQUOR = "SpoiledGlueLiquor"
F.GLUE_KEEPS_HOURS = 96
F.CAULDRON_GLUES = {
    { name = "Bone", raw = "RawBoneGlueLiquor", liquor = "BoneGlueLiquor", hours = 3, pieceMl = 125,
        items = { ["Base.SmallAnimalBone"] = true } },
    { name = "Fish", raw = "RawFishGlueLiquor", liquor = "FishGlueLiquor", hours = 2, pieceMl = 250,
        items = { [F.FISH_HEAD] = true } },
}
for _, glue in ipairs(F.CAULDRON_GLUES) do
    CauldronFluid.turnsHot(glue.raw, glue.liquor, glue.hours, F.GLUE_KEEPS_HOURS)
    CauldronFluid.goesOff(glue.raw, F.SPOILED_GLUE_LIQUOR)
    CauldronFluid.goesOff(glue.liquor, F.SPOILED_GLUE_LIQUOR)
    CauldronFluid.staysIn(glue.raw)
end
CauldronFluid.staysIn(F.SPOILED_GLUE_LIQUOR)

-- The makings a cauldron needs for all its water now, or nil when it holds anything but water.
function F.glueMakingsNeeded(cauldron, glue)
    if (cauldron.ml or 0) <= 0 or cauldron.fluid ~= "Water" or cauldron.parts then return nil end
    return math.ceil(cauldron.ml / glue.pieceMl - 1e-6)
end

-- Whether a piece can go in for glue: a degreased bone piece, a fish head not rotten.
function F.glueMaking(item, glue)
    return glue.items[item:getFullType()] == true and not item:isRotten() and F.boneForGlue(item)
end

-- Puts the makings in (TP Core's TPPutPieces): all the water's worth or none. hoursLeft has a piece's hours until it
-- would rot (math.huge: never). Returns how many went in.
function F.putGlueMakings(cauldron, glue, hoursLeft, now)
    local needed = F.glueMakingsNeeded(cauldron, glue)
    if not needed or #hoursLeft < needed then return 0 end
    cauldron.fluid = glue.raw
    cauldron.steamedHours, cauldron.held, cauldron.boiled = nil, nil, nil
    CauldronFluid.offBy(cauldron, now + F.GLUE_KEEPS_HOURS)
    for index = 1, needed do
        if hoursLeft[index] < math.huge then CauldronFluid.offBy(cauldron, now + math.max(hoursLeft[index], 0)) end
    end
    return needed
end

-- Hours until a piece would rot (Fish Heads), or math.huge for one that doesn't (bone).
function F.glueMakingHoursLeft(item)
    if item:getFullType() ~= F.FISH_HEAD then return math.huge end
    return math.max(item:getOffAgeMax() - item:getAge(), 0) * 24
end

-- A widened recipe's OnTest: Softened Glue gone off is no glue, wherever the recipe takes it from (the looks that
-- throw it out reach only what the player carries or sees).
function F.softenedGlueTest(item)
    return not (item:getFullType() == F.SOFTENED_GLUE and F.softenedGlueOff(item))
end

-- Every recipe that takes vanilla's Glue takes Softened Glue too (TP Core's Recipes: once, from OnInitWorld). Vanilla's
-- (module Base, none with an OnTest of its own in 42.22) also refuse it gone off; another mod's recipe may have an
-- OnTest, which can't be read and chained, so it is left as it is.
function F.applySoftenedGlue()
    local recipes = ScriptManager.instance:getAllCraftRecipes()
    local widened = 0
    for i = 0, recipes:size() - 1 do
        local recipe = recipes:get(i)
        local fullType = recipe:getScriptObjectFullType()
        local added = Recipes.addItems(fullType, { ["Base.Glue"] = { F.SOFTENED_GLUE } }, "TPFM")
        if added > 0 and fullType:sub(1, 5) == "Base." then
            recipe:Load(recipe:getName(), "{ OnTest = TraditionalPreservationFishMeat.softenedGlueTest, }")
        end
        widened = widened + added
    end
    return widened
end
Events.OnInitWorld.Add(F.applySoftenedGlue)
