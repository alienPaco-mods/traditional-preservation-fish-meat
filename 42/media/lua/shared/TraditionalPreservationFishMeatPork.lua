-- Traditional Preservation (Fish & Meat): the joints. The Leg of Pork (phase 6a): vanilla's pig gives Pork and Pork
-- Chops; a country ham wants the whole leg. Since 0.4.124 each big animal has one (F.JOINTS): a Brisket from cattle
-- (corned beef, smoked brisket), a Leg of Mutton or of Lamb (dry cured and smoked, as fenalar), a Haunch of Venison. A table row can't keep a pig's meat at vanilla's (its count rounds by the animal's
-- size and meat ratio, and from the ground it never gives less than one), so the legs come out of the Pork the pig
-- just gave instead: LEG_PORK pieces make one leg, which takes their food. At most LEG_SHARE of the Pork goes, and
-- LEG_MAX legs, so a pig on the Hook gives one or two, a big one three, and one from the ground usually none.
require "TraditionalPreservationFishMeat/Common"
require "Definitions/animal/AnimalPartsDefinitions"
require "Definitions/animal/ButcheringUtil"
local Action = require "TraditionalPreservationCore/Action"

TraditionalPreservationFishMeat = TraditionalPreservationFishMeat or {}
local F = TraditionalPreservationFishMeat

F.LEG_PORK = 5
F.LEG_SHARE = 0.5
F.LEG_MAX = 3
-- The adult pigs (type and breed); piglets have their own, leaner table.
F.LEG_ANIMALS = { sowlandrace = true, boarlandrace = true, sowlargeblack = true, boarlargeblack = true }

-- Each joint: the cut it's made of, how many of them (pieces), at most share of them, at most max joints, the
-- animals (type and breed) that give it, and the sandbox option that turns it off (the Leg of Pork's only).
F.JOINTS = {
    { item = F.LEG_OF_PORK, from = "Base.Pork", pieces = F.LEG_PORK, share = F.LEG_SHARE, max = F.LEG_MAX,
        animals = F.LEG_ANIMALS, option = "LegsOfPork" },
    { item = F.BRISKET, from = "Base.Beef", pieces = 3, share = 0.25, max = 2,
        animals = { cowangus = true, bullangus = true, cowsimmental = true, bullsimmental = true, cowholstein = true,
            bullholstein = true } },
    { item = F.LEG_OF_MUTTON, from = "Base.MuttonChop", pieces = 5, share = 0.5, max = 2,
        animals = { ewesuffolk = true, ramsuffolk = true, ewerambouillet = true, ramrambouillet = true,
            ewefriesian = true, ramfriesian = true } },
    { item = F.LEG_OF_LAMB, from = "TraditionalPreservationFishMeat.LambChop", pieces = 4, share = 0.5, max = 2,
        animals = { lambsuffolk = true, lambrambouillet = true, lambfriesian = true } },
    { item = F.HAUNCH, from = "Base.Venison", pieces = 4, share = 0.5, max = 2,
        animals = { doewhitetailed = true, buckwhitetailed = true } },
}

-- How many joints this many of its cuts make (the Leg of Pork's by default).
function F.jointsFrom(count, joint)
    joint = joint or F.JOINTS[1]
    return math.min(joint.max, math.floor(count * joint.share / joint.pieces))
end
function F.legsFrom(porkCount)
    return F.jointsFrom(porkCount, F.JOINTS[1])
end

-- The joint a row of a carcass gives, or nil.
function F.jointFor(part, carcass)
    local name = ButcheringUtil.getCarcassName(carcass)
    for _, joint in ipairs(F.JOINTS) do
        if part.item == joint.from and joint.animals[name] and (not joint.option or F.optionOn(joint.option)) then
            return joint
        end
    end
    return nil
end

-- Whether the sandbox lets butchering give legs. On unless the option says otherwise.
function F.legsEnabled()
    return F.optionOn("LegsOfPork")
end

-- The leg (any joint) takes the pieces' food and weight, summed, and the age of the oldest.
function F.fillLeg(leg, pieces)
    local hunger, calories, proteins, lipids, carbohydrates, age, weight = 0, 0, 0, 0, 0, 0, 0
    for _, piece in ipairs(pieces) do
        weight = weight + piece:getActualWeight()
        hunger = hunger + piece:getBaseHunger()
        calories = calories + piece:getCalories()
        proteins = proteins + piece:getProteins()
        lipids = lipids + piece:getLipids()
        carbohydrates = carbohydrates + piece:getCarbohydrates()
        age = math.max(age, piece:getAge())
    end
    leg:setBaseHunger(hunger)
    leg:setHungChange(hunger)
    F.setNutrients(leg, { calories = calories, proteins = proteins, lipids = lipids, carbohydrates = carbohydrates })
    leg:setAge(age)
    if weight > 0 then
        leg:setActualWeight(weight)
        leg:setWeight(weight)
        leg:setCustomWeight(true)
    end
end

local function cutsIn(inventory, fullType)
    local found = inventory:getAllType(fullType)
    local cuts = {}
    for i = 0, found:size() - 1 do cuts[found:get(i)] = true end
    return cuts
end

-- Turns some of the cuts just given into joints, the newest pieces first (in the inventory's order, so the same pieces
-- every time). Returns the text for the butchering log.
local function makeJoints(player, before, joint)
    local inventory = player:getInventory()
    local given = {}
    local found = inventory:getAllType(joint.from)
    for i = 0, found:size() - 1 do
        if not before[found:get(i)] then table.insert(given, found:get(i)) end
    end
    local text = ""
    for _ = 1, F.jointsFrom(#given, joint) do
        local pieces = {}
        for _ = 1, joint.pieces do table.insert(pieces, table.remove(given)) end
        local made = instanceItem(joint.item)
        F.fillLeg(made, pieces)
        for _, piece in ipairs(pieces) do
            Action.removeItem(piece)
            sendRemoveItemFromContainer(inventory, piece)
        end
        inventory:AddItem(made)
        sendAddItemToContainer(inventory, made)
        text = text .. made:getDisplayName() .. "\r\n"
    end
    return text
end

local addAnimalPart = ButcheringUtil.addAnimalPart
function ButcheringUtil.addAnimalPart(part, player, carcass, fromGround)
    local joint = F.jointFor(part, carcass)
    if not joint then return addAnimalPart(part, player, carcass, fromGround) end
    local before = cutsIn(player:getInventory(), joint.from)
    local text = addAnimalPart(part, player, carcass, fromGround) or ""
    return text .. makeJoints(player, before, joint)
end
