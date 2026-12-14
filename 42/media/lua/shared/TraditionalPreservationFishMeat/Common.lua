-- Traditional Preservation (Fish & Meat): what every file of the mod shares, on the mod's table: the items the code
-- names, one constant each, and the small helpers for food values, names, the sandbox and vanilla's parts tables.
-- Every file that uses one requires this, so they are there whatever order the files load in.
TraditionalPreservationFishMeat = TraditionalPreservationFishMeat or {}
local F = TraditionalPreservationFishMeat

-- The items.
local function item(name) return "TraditionalPreservationFishMeat." .. name end
F.PRESSED_FISH = item("SaltPressedFish")
F.SALT_DRIED = item("SaltDriedFish")
F.SOAKED_SALT_FISH = item("SoakedSaltFish")
F.GUTTED_FISH = item("GuttedFish")
F.FISH_HALF = item("FishHalf")
F.COLD_DRIED = item("ColdDriedFish")
F.SOAKED_COLD_FISH = item("SoakedColdFish")
F.HOT_FISH = item("HotSmokedFish")
F.COLD_FISH_OUT = item("ColdSmokedFish")
F.FISH_HEAD = item("FishHead")
F.FISH_GLUE_LIQUOR = item("PotOfFishGlueLiquor")
F.FISH_GLUE_LIQUOR_FORGED = item("PotForgedFishGlueLiquor")
F.BONE_GLUE_LIQUOR = item("PotOfBoneGlueLiquor")
F.BONE_GLUE_LIQUOR_FORGED = item("PotForgedBoneGlueLiquor")
F.GLUE_JELLY = item("GlueJelly")
F.GLUE_CAKE = item("GlueCake")
F.SOFTENED_GLUE = item("SoftenedGlue")
F.CURED_MEAT = item("SaltCuredMeat")
F.CHARQUE = item("Charque")
F.SOAKED_CHARQUE = item("SoakedCharque")
F.HOT_MEAT = item("HotSmokedMeat")
F.DRY_CURED = item("DryCuredMeat")
F.LEG_OF_PORK = item("LegOfPork")
F.BRISKET = item("Brisket")
F.LEG_OF_MUTTON = item("LegOfMutton")
F.LEG_OF_LAMB = item("LegOfLamb")
F.HAUNCH = item("HaunchOfVenison")
F.COUNTRY_HAM = item("CountryHam")
F.HOT_SLICE = item("HotSmokedMeatSlice")
F.DRY_CURED_SLICE = item("DryCuredMeatSlice")
F.HAM_SLICE = item("CountryHamSlice")
F.BLOOD_SAUSAGE = item("BloodSausage")
F.RAW_BLOOD_SAUSAGE = item("RawBloodSausage")
F.SMOKED_BLOOD_SAUSAGE = item("SmokedBloodSausage")
F.FRESH_SAUSAGE = item("FreshSausage")
F.SMOKED_SAUSAGE = item("SmokedSausage")
F.CASING_ITEM = item("RawCasings")
F.CROCK = item("CrockOfPottedMeat")
F.POTTED_SCOOP = item("PottedMeatPortion")
F.BALE_TYPE = item("StockfishBale")

-- A food item's calories, proteins, lipids and carbohydrates, from a table with those fields.
local NUTRIENTS = { "Calories", "Proteins", "Lipids", "Carbohydrates" }
function F.setNutrients(item, food)
    item:setCalories(food.calories)
    item:setProteins(food.proteins)
    item:setLipids(food.lipids)
    item:setCarbohydrates(food.carbohydrates)
end

-- Multiplies a food item's calories, proteins, lipids and carbohydrates by share.
function F.scaleNutrients(item, share)
    for _, name in ipairs(NUTRIENTS) do item["set" .. name](item, item["get" .. name](item) * share) end
end

-- A food's values now, or a share of them: hunger, calories, carbohydrates, lipids and proteins.
function F.foodOf(item, share)
    share = share or 1
    return {
        hunger = item:getHungChange() * share, calories = item:getCalories() * share,
        carbohydrates = item:getCarbohydrates() * share, lipids = item:getLipids() * share,
        proteins = item:getProteins() * share,
    }
end

-- Empties a table in place: recipe data is pooled with its ModData (ENGINE_NOTES), so a new run starts from this.
function F.clearModData(modData)
    local keys = {}
    for key in pairs(modData) do keys[#keys + 1] = key end
    for _, key in ipairs(keys) do modData[key] = nil end
end

-- Gives an item a name of its own.
function F.nameAs(item, name)
    item:setName(name)
    item:setCustomName(true)
end

-- Whether a created item is the empty pot a recipe hands back, not the food.
function F.isEmptyPot(item)
    local fullType = item:getFullType()
    return fullType == "Base.Pot" or fullType == "Base.PotForged"
end

-- A switch in the mod's sandbox options: on unless the option says otherwise.
function F.optionOn(name)
    local options = SandboxVars and SandboxVars.TraditionalPreservationFishMeat
    return not options or options[name] ~= false
end

-- Gives an animal (a key of vanilla's AnimalPartsDefinitions.animals) a parts table of its own, a copy of the one its
-- breeds share, so a row can differ by breed (fat). The rows themselves stay shared; they're never changed. Once an
-- animal; returns its table, or nil if vanilla has no such animal.
local ownParts = {}
function F.ownParts(name)
    local definition = AnimalPartsDefinitions and AnimalPartsDefinitions.animals and AnimalPartsDefinitions.animals[name]
    if not definition or not definition.parts then return nil end
    if ownParts[name] ~= definition.parts then
        local copy = {}
        for index, row in ipairs(definition.parts) do copy[index] = row end
        definition.parts = copy
        ownParts[name] = copy
    end
    return definition.parts
end

-- Puts a row for item into the parts table of each of the animals named (keys of vanilla's
-- AnimalPartsDefinitions.animals), once however often it runs; each animal has its own table (F.ownParts). With
-- enabled false, only takes it out. An animal vanilla no longer has is skipped.
function F.setPartRow(item, minNb, maxNb, animals, enabled)
    for _, name in ipairs(animals) do
        local parts = F.ownParts(name)
        if parts then
            for index = #parts, 1, -1 do
                if parts[index].item == item then table.remove(parts, index) end
            end
            if enabled ~= false then table.insert(parts, { item = item, minNb = minNb, maxNb = maxNb }) end
        end
    end
end

return F
