-- Checks the Leg of Pork (6a): legs made from the Pork a pig gives, outside the game.
-- Run from the mod folder: luajit tests/test_pork.lua
local H = dofile((os.getenv("TPCORE") or "../TraditionalPreservationCore") .. "/tests/harness.lua")
local check, near = H.check, H.near
H.useModPaths()
H.installEvents()
H.installGetText()

-- A piece of food, as vanilla's butchering leaves it.
local function food(fullType, values)
    local item = { fullType = fullType, values = values or {} }
    function item:getFullType() return self.fullType end
    for _, field in ipairs({ "BaseHunger", "Calories", "Proteins", "Lipids", "Carbohydrates", "Age", "ActualWeight", "Weight" }) do
        item["get" .. field] = function(self) return self.values[field] or 0 end
        item["set" .. field] = function(self, amount) self.values[field] = amount end
    end
    function item:setHungChange(hungChange) self.values.HungChange = hungChange end
    function item:getDisplayName() return "Leg of Pork" end
    function item:getContainer() return self.container end
    function item:setCustomWeight(custom) self.values.CustomWeight = custom end
    return item
end

local inventory = { items = {} }
function inventory:getAllType(fullType)
    local found = {}
    for _, item in ipairs(self.items) do
        if item:getFullType() == fullType then table.insert(found, item) end
    end
    return H.list(found)
end
function inventory:AddItem(item) item.container = self table.insert(self.items, item) end
function inventory:Remove(item)
    for index, held in ipairs(self.items) do
        if held == item then table.remove(self.items, index) item.container = nil return end
    end
end
local player = { getInventory = function() return inventory end }
function sendAddItemToContainer() end
function sendRemoveItemFromContainer() end
function instanceItem(fullType) return food(fullType) end

-- Vanilla's addAnimalPart gives `given` pieces of whatever row it is asked for.
local given, numbered = 0, false
ButcheringUtil = {
    addAnimalPart = function(part)
        for n = 1, given do
            -- numbered: each piece's calories are its place in the inventory, so a leg says which pieces it took.
            inventory:AddItem(food(part.item, { BaseHunger = -0.6, Calories = numbered and n or 300, Proteins = 50, Lipids = 12, Age = 0.5,
                ActualWeight = 0.75 }))
        end
        return "pork\r\n"
    end,
    getCarcassName = function(carcass) return carcass end,
}
package.loaded["Definitions/animal/AnimalPartsDefinitions"] = true
package.loaded["Definitions/animal/ButcheringUtil"] = true
dofile("42/media/lua/shared/TraditionalPreservationFishMeat.lua")
dofile("42/media/lua/shared/TraditionalPreservationFishMeatPork.lua")
local F = TraditionalPreservationFishMeat

local function count(fullType) return inventory:getAllType(fullType):size() end
local function butcher(carcass, pieces, item)
    inventory.items, given = {}, pieces
    return ButcheringUtil.addAnimalPart({ item = item or "Base.Pork" }, player, carcass, false)
end

check("half the Pork at most, five a leg, three at most", F.legsFrom(4) == 0 and F.legsFrom(10) == 1 and F.legsFrom(19) == 1
    and F.legsFrom(20) == 2 and F.legsFrom(60) == 3)
local text = butcher("sowlandrace", 22)
check("a pig with 22 Pork gives 2 legs and keeps 12 Pork", count(F.LEG_OF_PORK) == 2 and count("Base.Pork") == 12)
check("the log names the legs", text == "pork\r\nLeg of Pork\r\nLeg of Pork\r\n")
local leg = inventory:getAllType(F.LEG_OF_PORK):get(0)
check("a leg holds five pieces' food", near(leg.values.Calories, 1500) and near(leg.values.BaseHunger, -3)
    and near(leg.values.HungChange, -3) and near(leg.values.Proteins, 250) and leg.values.Age == 0.5)
check("and their weight, its own", near(leg.values.ActualWeight, 3.75) and near(leg.values.Weight, 3.75) and leg.values.CustomWeight)
-- B2 (2026-11-14): the pieces come in the inventory's order, not pairs()' (rule 9), so the same five make each leg.
numbered = true
butcher("sowlandrace", 22)
local legs = inventory:getAllType(F.LEG_OF_PORK)
check("each leg takes the newest five pieces left, the same ones every time",
    legs:size() == 2 and near(legs:get(0).values.Calories, 22 + 21 + 20 + 19 + 18) and near(legs:get(1).values.Calories, 17 + 16 + 15 + 14 + 13))
numbered = false
butcher("sowlandrace", 4)
check("from the ground, too few Pork make no leg", count(F.LEG_OF_PORK) == 0 and count("Base.Pork") == 4)
butcher("pigletlandrace", 22)
check("a piglet gives none", count(F.LEG_OF_PORK) == 0)
butcher("sowlandrace", 22, "Base.PorkChop")
check("nor do Pork Chops", count(F.LEG_OF_PORK) == 0)
-- The other joints: from their animal's cut, their own share and number.
butcher("bullangus", 24, "Base.Beef")
check("cattle: a quarter of the Beef at most, three a Brisket, two at most", count(F.BRISKET) == 2 and count("Base.Beef") == 18)
butcher("cowholstein", 11, "Base.Beef")
butcher("cowholstein", 12, "Base.Beef")
check("twelve make one", count(F.BRISKET) == 1 and count("Base.Beef") == 9)
butcher("cowcalfangus", 24, "Base.Beef")
check("a calf gives none", count(F.BRISKET) == 0)
butcher("ewesuffolk", 20, "Base.MuttonChop")
check("a sheep: two Legs of Mutton of five chops each", count(F.LEG_OF_MUTTON) == 2 and count("Base.MuttonChop") == 10)
butcher("lambsuffolk", 8, "TraditionalPreservationFishMeat.LambChop")
check("a lamb: a Leg of Lamb of four chops", count(F.LEG_OF_LAMB) == 1 and count("TraditionalPreservationFishMeat.LambChop") == 4)
butcher("buckwhitetailed", 40, "Base.Venison")
check("a deer: two Haunches of Venison", count(F.HAUNCH) == 2 and count("Base.Venison") == 32)
butcher("fawnwhitetailed", 40, "Base.Venison")
check("a fawn none", count(F.HAUNCH) == 0)
SandboxVars = { TraditionalPreservationFishMeat = { LegsOfPork = false } }
butcher("bullangus", 24, "Base.Beef")
check("the legs' sandbox option leaves the other joints", count(F.BRISKET) == 2)
butcher("boarlargeblack", 22)
check("off in the sandbox, all Pork as in vanilla", count(F.LEG_OF_PORK) == 0 and count("Base.Pork") == 22)
SandboxVars = nil
H.done()
