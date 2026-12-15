-- Checks fish glue and bone glue outside the game. Run from the mod folder: luajit tests/test_glue.lua
local H = dofile((os.getenv("TPCORE") or "../TraditionalPreservationCore") .. "/tests/harness.lua")
local check, near = H.check, H.near
function getItemNameFromFullType(fullType) return (fullType:gsub("^[^.]*%.", "")) end
H.useModPaths()
H.installClock(100)
H.installModData()
H.installEvents()
H.installGetText()
local widened = {}
package.preload["TraditionalPreservationCore/Recipes"] = function()
    return { addItems = function(fullName, extra) widened[fullName] = extra; return fullName == "Base.FixWithGlue" and 1 or 0 end }
end
dofile("42/media/lua/shared/TraditionalPreservationFishMeat.lua")
dofile("42/media/lua/shared/TraditionalPreservationFishMeatGlue.lua")
local F = TraditionalPreservationFishMeat
local DryingCloth = require "TraditionalPreservationCore/DryingCloth"

local function item(fullType, extra)
    local it = { fullType = fullType, modData = {}, age = 0 }
    function it:getFullType() return self.fullType end
    function it:getModData() return self.modData end
    function it:isBurnt() return self.burnt == true end
    function it:isRotten() return self.rotten == true end
    function it:getAge() return self.age end
    function it:setAge(age) self.age = age end
    function it:getFluidContainer() return self.fluid end
    for key, value in pairs(extra or {}) do it[key] = value end
    return it
end
local script = io.open("42/media/scripts/TraditionalPreservationFishMeat_Glue.txt"):read("*a")
local function recipe(name) return script:match("craftRecipe " .. name .. "\n    {(.-)\n    }\n") end

-- Fish glue: six heads simmered into a liquor, cooked down and strained into an empty bottle as vanilla's Glue.
local liquorRecipe = recipe("MakeFishGlueLiquor")
check("six fish heads and 1.5 L of water in a pot make fish glue liquor", liquorRecipe
    and liquorRecipe:find("item 6 [TraditionalPreservationFishMeat.FishHead] flags[ItemCount]", 1, true)
    and liquorRecipe:find("-fluid 1.5 categories[Water]", 1, true))
local strain = recipe("StrainFishGlue")
check("only cooked liquor strains, into an empty bottle, as Glue that notes its bottle", strain
    and strain:find("IsCookedFoodItem", 1, true) and strain:find("item 1 Base.Glue", 1, true)
    and strain:find("Base.BottleCrafted", 1, true) and strain:find("OnTest = TraditionalPreservationFishMeat.glueLiquorReady,", 1, true)
    and strain:find("OnCreate = TraditionalPreservationFishMeat.onCreateFishGlue,", 1, true))
local liquor = item(F.FISH_GLUE_LIQUOR)
check("cooked liquor strains", F.glueLiquorReady(liquor))
liquor.burnt = true
check("burnt liquor doesn't", not F.glueLiquorReady(liquor))
local bottle = item("Base.WineOpen", { fluid = { isEmpty = function() return true end } })
check("an empty bottle takes the glue", F.glueLiquorReady(bottle))
bottle.fluid = { isEmpty = function() return false end, getAmount = function() return 0.7 end,
    getPrimaryFluidAmount = function() return 0.7 end,
    getPrimaryFluid = function() return { getFluidTypeString = function() return "Wine" end } end }
check("a bottle with wine in it doesn't", not F.glueLiquorReady(bottle))

-- Bone glue: 12 degreased Bone Pieces simmered 3 hours in 1.5 L (a pot holds no more), poured out as Glue Jelly.
local bones = recipe("MakeBoneGlueLiquor")
check("12 Bone Pieces and 1.5 L of water in a pot make bone glue liquor, degreased bone only", bones
    and bones:find("item 12 [Base.SmallAnimalBone] flags[ItemCount]", 1, true) and bones:find("-fluid 1.5 categories[Water]", 1, true)
    and bones:find("OnTest = TraditionalPreservationFishMeat.boneForGlue,", 1, true))
check("the liquor simmers 3 hours, burns at 6", script:match("item PotOfBoneGlueLiquor\n    {(.-)\n    }"):find("MinutesToCook = 180,", 1, true)
    and script:match("item PotOfBoneGlueLiquor\n    {(.-)\n    }"):find("MinutesToBurn = 360,", 1, true))
local piece = item("Base.SmallAnimalBone")
check("a raw bone piece is refused (its fat spoils glue)", not F.boneForGlue(piece))
piece.modData.boiled = true
check("a boiled one is taken", F.boneForGlue(piece) and F.boneForGlue(item("Base.Pot")))
local pour = recipe("PourOutGlueJelly")
check("only cooked bone liquor pours out as Glue Jelly, the pot back", pour and pour:find("IsCookedFoodItem", 1, true)
    and pour:find("item 1 TraditionalPreservationFishMeat.GlueJelly", 1, true))
local boneLiquor = item(F.BONE_GLUE_LIQUOR)
boneLiquor.burnt = true
check("burnt bone liquor doesn't pour", not F.glueLiquorReady(boneLiquor))

-- On the cloth: 5 days at full speed, best 10-20 C, ruined over 30 C, gone off wet at 4 days old.
local kind = DryingCloth.kind("boneGlue")
check("Glue Jelly lies on the Drying Cloth, a lot a fifth of it", kind and kind.types[F.GLUE_JELLY] and kind.room == 10
    and kind.hours == 120 and kind.killAbove == 30)
check("full speed from 10 to 20 C, half at 5, none frozen", near(kind.drying.rate(15), 1) and near(kind.drying.rate(5), 0.5)
    and kind.drying.rate(0) == 0 and kind.drying.rate(25) < 1)
check("its tiles: wet, dry and gone off at each spot", kind.sprite(0, "wet") == "traditionalpreservationfishmeat_02_472"
    and kind.sprite(4, "dead") == "traditionalpreservationfishmeat_02_486")
local jelly = item(F.GLUE_JELLY, { age = 1 })
check("rotten jelly can't go on", kind.layable(item(F.GLUE_JELLY, { rotten = true })) ~= nil and kind.layable(jelly) == nil)
local lot = { data = kind.lay({ jelly }, 100), dry = { age = 0 } }
check("laid a day old, it has kept 24 hours", lot.data.kept == 24)
lot.dry.age = 60
check("half dried over 50 hours, they count as about 29 (wetness squared)", kind.goesOff(lot, 150) == nil
    and near(lot.data.kept, 24 + 50 * (1 + 0.5 + 0.25) / 3, 1e-6))
lot.dry.age = 120
kind.goesOff(lot, 200)
check("dry at full speed within its keeping, it never goes off", lot.data.kept < F.GLUE_KEEP_HOURS)
local stalled = { data = kind.lay({ item(F.GLUE_JELLY) }, 100), dry = { age = 0 } }
check("not drying at all, it goes off at 4 days, the share of the stretch where it turned",
    near(kind.goesOff(stalled, 200), 96 / 100) and kind.goesOff(stalled, 210) == 0)
local byFire = { data = kind.lay({ item(F.GLUE_JELLY) }, 0), dry = { age = 0 } }
for hour = 1, 176 do byFire.dry.age = math.min(hour * 120 / 176, 120); kind.goesOff(byFire, hour) end
check("by a banked fire (7 days) it dries before it goes off", byFire.data.kept < F.GLUE_KEEP_HOURS)

-- How it keeps on the cloth, for the window's hover.
local fresh = { data = { kept = 0 }, dry = { age = 0 } }
check("drying at full speed (5 days) it keeps till dry", kind.keepsFor(fresh, 120) == nil)
check("waiting (a shut room, frost) it goes off in its 96 hours", near(kind.keepsFor(fresh, nil), 96))
local slow = { data = { kept = 0 }, dry = { age = 0 } }
local offIn = kind.keepsFor(slow, 600)
check("drying very slowly (25 days) it goes off first, the hour its kept hours reach 96", offIn and offIn < 600
    and near(600 / 3 * (1 - (1 - offIn / 600) ^ 3), 96, 1e-6))

local inventory = { added = {} }
function inventory:AddItem(fullType) local it = item(fullType); table.insert(self.added, it); return it end
kind.give(lot, inventory, "dry")
kind.give({ data = { kept = 48 } }, inventory, "wet")
kind.give(lot, inventory, "dead")
check("dry gives a Glue Cake, wet the jelly as old as it has kept, gone off nothing", #inventory.added == 2
    and inventory.added[1].fullType == F.GLUE_CAKE and inventory.added[2].fullType == F.GLUE_JELLY and near(inventory.added[2].age, 2))
H.setHours(124)

-- The cauldron: water only, the makings for all of it at the pots' ratio, all or none.
local cauldron = { ml = 15000, fluid = "Water" }
local boneGlue, fishGlue = F.CAULDRON_GLUES[1], F.CAULDRON_GLUES[2]
check("15 L of water needs 120 bone pieces or 60 fish heads", F.glueMakingsNeeded(cauldron, boneGlue) == 120
    and F.glueMakingsNeeded(cauldron, fishGlue) == 60)
check("a full 60 L, 480 bone pieces", F.glueMakingsNeeded({ ml = 60000, fluid = "Water" }, boneGlue) == 480)
check("anything but water takes none", F.glueMakingsNeeded({ ml = 1000, fluid = "Lard" }, boneGlue) == nil
    and F.glueMakingsNeeded({ ml = 0 }, boneGlue) == nil)
local few = {}
for index = 1, 119 do few[index] = math.huge end
check("too few makings: nothing goes in", F.putGlueMakings(cauldron, boneGlue, few, 124) == 0 and cauldron.fluid == "Water")
few[120] = math.huge
few[121] = math.huge
check("enough: the needed count goes in, the water is raw bone liquor", F.putGlueMakings(cauldron, boneGlue, few, 124) == 120
    and cauldron.fluid == "RawBoneGlueLiquor" and cauldron.offAt == 124 + 96)
local heads = { ml = 1500, fluid = "Water" }
local hoursLeft = { 30, 200, 200, 200, 200, 200 }
check("fish heads: it goes off when the oldest head would have", F.putGlueMakings(heads, fishGlue, hoursLeft, 124) == 6
    and heads.offAt == 124 + 30)
check("only degreased bone and fresh heads go in", not F.glueMaking(item("Base.SmallAnimalBone"), boneGlue)
    and F.glueMaking(item("Base.SmallAnimalBone", { modData = { boiled = true } }), boneGlue)
    and not F.glueMaking(item(F.FISH_HEAD, { rotten = true }), fishGlue) and F.glueMaking(item(F.FISH_HEAD), fishGlue))
check("a bone never rots, a head by its age", F.glueMakingHoursLeft(item("Base.SmallAnimalBone")) == math.huge
    and F.glueMakingHoursLeft(item(F.FISH_HEAD, { age = 1, getOffAgeMax = function() return 6 end })) == 120)
local cauldronLiquor = item("Base.Bucket", { fluid = { isEmpty = function() return false end, getPrimaryFluid = function()
    return { getFluidTypeString = function() return "FishGlueLiquor" end } end, getPrimaryFluidAmount = function() return 1.5 end,
    getAmount = function() return 1.5 end } })
check("a container of the cauldron's liquor passes the glue recipes' test", F.glueLiquorReady(cauldronLiquor))
check("1.5 L of the liquor bottles a Glue, or pours a Glue Jelly, the container kept",
    recipe("BottleFishGlue"):find("-fluid 1.5 [FishGlueLiquor]", 1, true) and recipe("BottleFishGlue"):find("item 1 Base.Glue", 1, true)
    and recipe("PourOutGlueJellyFromLiquor"):find("-fluid 1.5 [BoneGlueLiquor]", 1, true))

-- Softened Glue: a cake in 0.2 L of water; 5 uses where Glue is taken; off in 3 days.
local soften = recipe("SoftenGlueCake")
check("a Glue Cake softens in 0.2 L of water, the container kept", soften and soften:find("item 1 [TraditionalPreservationFishMeat.GlueCake]", 1, true)
    and soften:find("-fluid 0.2 [Water]", 1, true) and soften:find("OnCreate = TraditionalPreservationFishMeat.onCreateSoftenedGlue,", 1, true))
check("Softened Glue has 5 uses, as Glue", script:match("item SoftenedGlue\n    {(.-)\n    }"):find("UseDelta = 0.2,", 1, true))
local softened = item(F.SOFTENED_GLUE)
F.onCreateSoftenedGlue({ getAllCreatedItems = function() return H.list({ softened }) end })
check("softening notes when", softened.modData.softenedAt == 124)
check("good for 3 days", not F.softenedGlueOff(softened, 124 + 71) and F.softenedGlueOff(softened, 124 + 72))
check("a looted one never goes off", not F.softenedGlueOff(item(F.SOFTENED_GLUE), 9999))
local loaded = {}
ScriptManager = { instance = { getAllCraftRecipes = function()
    local function named(name) return { getScriptObjectFullType = function() return name end, getName = function() return name end,
        Load = function(_, _, text) loaded[name] = text end } end
    return H.list({ named("Base.FixWithGlue"), named("Base.MakeTimer") })
end } }
check("every recipe that takes Glue takes Softened Glue too", F.applySoftenedGlue() == 1
    and widened["Base.FixWithGlue"]["Base.Glue"][1] == F.SOFTENED_GLUE and widened["Base.MakeTimer"] ~= nil)
check("a widened vanilla recipe refuses Softened Glue gone off, wherever it lies; others untouched",
    loaded["Base.FixWithGlue"] == "{ OnTest = TraditionalPreservationFishMeat.softenedGlueTest, }" and loaded["Base.MakeTimer"] == nil)
local stale = item(F.SOFTENED_GLUE)
stale.modData.softenedAt = 0
check("the test: good glue and anything else pass, Softened Glue past 3 days fails", F.softenedGlueTest(softened)
    and F.softenedGlueTest(item("Base.Glue")) and (function()
        local now = getGameTime
        getGameTime = function() return { getWorldAgeHours = function() return 100 end } end
        local result = not F.softenedGlueTest(stale)
        getGameTime = now
        return result
    end)())

H.done()
