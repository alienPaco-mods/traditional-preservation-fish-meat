-- Checks the curing rules outside the game. Run from the mod folder: luajit tests/test_curing.lua
local H = dofile((os.getenv("TPCORE") or "../TraditionalPreservationCore") .. "/tests/harness.lua")
H.useModPaths()
local hours = 100
ModData = { tables = {} }
function ModData.getOrCreate(key)
    ModData.tables[key] = ModData.tables[key] or {}
    return ModData.tables[key]
end
function getGameTime()
    return { getWorldAgeHours = function() return hours end, getMonth = function() return 0 end }
end
local keptShare
function ZombRandFloat(low, high)
    keptShare = low + (high - low) * 0.5
    return keptShare
end
ItemTag = { UNCUT_FISH = "uncut", SALT = "salt", FISH_MEAT = "fishmeat" }
local nextRoll = 0
function ZombRand(limit) return nextRoll % limit end
-- The real EN texts, so the names tested are the ones players see.
H.installGetText()
function getItemNameFromFullType(fullType)
    if fullType == "Base.FishFillet" then return "Fish Fillet" end
    return (fullType:gsub("^[^.]*%.", ""))
end
local initHandlers = {}
Events = { OnInitGlobalModData = { Add = function(handler) table.insert(initHandlers, handler) end } }
local function onInit() for _, handler in ipairs(initHandlers) do handler() end end
local loaded = {}
ScriptManager = { instance = {} }
function ScriptManager.instance:getCraftRecipe(name)
    return { Load = function(_, recipeName, text) loaded[recipeName] = text end, getName = function() return (name:gsub("^Base%.", "")) end }
end
dofile("42/media/lua/shared/TraditionalPreservationFishMeat.lua")
dofile("42/media/lua/shared/TraditionalPreservationFishMeatSmokehouse.lua")
local T = TraditionalPreservationFishMeat

local check = H.check

local function near(a, b) return math.abs(a - b) < 0.0001 end

-- A piece hung alone on a rack at place (the racks' record, TraditionalPreservationFishMeatRack.lua): the rack and
-- the piece. step brings it up to now at place.
local function hang(item, place)
    local rack = {}
    return rack, T.hangPiece(rack, item, place or "Open", T.getLedger(), hours)
end
local function step(rack, place)
    T.updateRack(rack, place or "Open", T.getLedger(), hours)
end

local list = H.list

local function newRecipeData(time, fish, created, name)
    local craftRecipeData = { modData = {}, elapsed = 0 }
    function craftRecipeData:getModData() return self.modData end
    function craftRecipeData:setElapsedTime(elapsedTime) self.elapsed = elapsedTime end
    function craftRecipeData:getRecipe() return { getTime = function() return time end, getName = function() return "TraditionalPreservationFishMeat." .. (name or "PressSaltedFish") end } end
    function craftRecipeData:getAllInputItemsWithFlag(flag)
        assert(flag == "ItemCount", "the fish input is marked with ItemCount")
        return list(fish or {})
    end
    function craftRecipeData:getAllCreatedItems() return list(created or {}) end
    function craftRecipeData:getAllKeepInputItems() return list(craftRecipeData.kept or {}) end
    return craftRecipeData
end

local function newFood(fullType, values)
    local food = { fullType = fullType, values = values }
    for _, name in ipairs({ "Calories", "Proteins", "Lipids", "Carbohydrates", "BaseHunger", "HungChange", "ActualWeight" }) do
        food["get" .. name] = function(self) return self.values[name] or 0 end
        food["set" .. name] = function(self, value) self.values[name] = value end
    end
    function food:getFullType() return self.fullType end
    function food:getDisplayName() return self.name or self.displayName or "Fish" end
    function food:setTooltip(tooltip) self.tooltip = tooltip end
    function food:setUnhappyChange(unhappyChange) self.unhappy = unhappyChange end
    function food:setCustomWeight(customWeight) self.customWeight = customWeight end
    function food:isCustomWeight() return self.customWeight == true end
    function food:getModData() self.modData = self.modData or {}; return self.modData end
    function food:setName(name) self.name = name end
    function food:setCustomName(customName) self.customName = customName end
    function food:getModelIndex() return self.modelIndex or -1 end
    function food:setModelIndex(modelIndex) self.modelIndex = modelIndex end
    function food:hasTag(tag)
        if tag == ItemTag.SALT then return self.salt == true end
        local meat = { ["Base.Beef"] = true, ["Base.Steak"] = true, ["Base.MuttonChop"] = true, ["Base.Venison"] = true,
            ["Base.ChickenWhole"] = true, ["Base.TurkeyLegs"] = true, ["Base.Rabbitmeat"] = true }
        if tag == ItemTag.FISH_MEAT then return self.fullType:sub(1, 5) == "Base." and not meat[self.fullType] end
        return tag == ItemTag.UNCUT_FISH and self.fullType:sub(1, 5) == "Base." and self.fullType ~= "Base.FishFillet" and not meat[self.fullType]
    end
    function food:setWeight(weight) self.weight = weight end
    function food:getOffAge() return self.offAge or 120 end
    function food:getOffAgeMax() return self.offAgeMax or 180 end
    function food:setOffAge(offAge) self.offAge = offAge end
    function food:setOffAgeMax(offAgeMax) self.offAgeMax = offAgeMax end
    function food:getThirstChange() return self.thirst or 0 end
    function food:setThirstChange(thirstChange) self.thirst = thirstChange end
    function food:setAge(age) self.age = age end
    function food:getAge() return self.age or 0 end
    function food:isRotten() return false end
    function food:isFrozen() return false end
    function food:isCooked() return false end
    function food:isBurnt() return false end
    return food
end

local MILD = { temperature = 20, humidity = 0.4, precipitation = 0 }

-- Recipe times
onInit()
check("no recipe times are set: the tub and the racks keep their own clocks", next(loaded) == nil)

-- Rates
check("freezing air dries nothing", T.temperatureRate(-5) == 0 and T.temperatureRate(0) == 0)
check("10 C matches vanilla's squared curve", near(T.temperatureRate(10), 0.25))
check("20 C is the top rate, so heat can't beat 12 days", T.temperatureRate(20) == 1 and T.temperatureRate(55) == 1)
check("dry air is full speed", T.airRate(0.3) == 1 and T.airRate(0.5) == 1)
check("saturated air is the slowest", near(T.airRate(1), T.DAMP_AIR_RATE))
check("damp air falls between", T.airRate(0.75) < 1 and T.airRate(0.75) > T.DAMP_AIR_RATE)

-- Ledger
local ledger = T.newLedger(0)
T.advance(ledger, 10, MILD)
check("good weather counts hour for hour", near(ledger.open, 10))
check("a roof slows drying", near(ledger.sheltered, 10 * T.SHELTERED_RATE))

local before, beforeSheltered = ledger.open, ledger.sheltered
T.advance(ledger, 11, { temperature = 20, humidity = 0.4, precipitation = 1 })
check("rain stops open drying", ledger.open == before and ledger.wetness == 1)
check("rain doesn't reach a sheltered frame", ledger.sheltered > beforeSheltered)

T.advance(ledger, 11.5, MILD)
check("wet fish doesn't dry until the wet has gone", ledger.open == before and ledger.wetness > 0)
T.advance(ledger, 14, MILD)
check("then drying picks up again", ledger.wetness == 0 and ledger.open > before)

local snowy = T.newLedger(0)
T.advance(snowy, 1 / 6, { temperature = -2, humidity = 0.4, precipitation = 1, isSnow = true })
local rainy = T.newLedger(0)
T.advance(rainy, 1 / 6, { temperature = 5, humidity = 0.4, precipitation = 1 })
check("snow wets half as fast", near(snowy.wetness * 2, rainy.wetness))

local still = T.newLedger(5)
T.advance(still, 5, MILD)
check("no time passing changes nothing", still.open == 0)

-- Pressing
check("small fish press for a day", T.pressHours(0.3) == 24 and T.pressHours(T.PRESS_SMALL_WEIGHT) == 24)
check("fish of about a kilo or more, two", T.pressHours(T.PRESS_BIG_WEIGHT) == 48 and T.pressHours(T.SALT_WHOLE_MAX) == 48)
check("in between by weight", near(T.pressHours((T.PRESS_SMALL_WEIGHT + T.PRESS_BIG_WEIGHT) / 2), 36))

function instanceItem(fullType) return newFood(fullType, {}) end
-- A tub packed with pieces of one type, by weight.
local function packedTub(fullType, weights)
    local tub = {}
    for _, weight in ipairs(weights) do T.putInTub(tub, T.tubPiece(newFood(fullType, { ActualWeight = weight }), hours)) end
    return tub
end
local function tubShare(tub) return tub.stage == "Done" and 1 or tub.tubDone / tub.pressHours end
-- The tub cures by its place's temperature (0.4.34): the game's ledger, warm here, so hour for hour.
-- The game's ledger now (a test that clears ModData gets a fresh one).
local function tubWeather(celsius)
    local ledger = T.getLedger()
    ledger.seasonTemperature = celsius
    T.advance(ledger, hours, { temperature = celsius, humidity = 0.4, precipitation = 0 })
    return ledger
end
do
tubWeather(15)
local press = packedTub(T.GUTTED_FISH, { 0.4, 3, 0.6 })
T.startTub(press, "fish", T.getLedger())
check("the heaviest fish sets the batch's hours", press.pressHours == 48 and press.tubDone == 0 and press.stage == "Curing")
hours = hours + T.PRESS_HOURS / 2
T.updateTub(press, tubWeather(15), hours)
check("half the hours is half the press", near(tubShare(press), 0.5))
hours = hours + 100
T.updateTub(press, tubWeather(15), hours)
check("time away finishes the press", press.stage == "Done" and press.doneHour == hours)

local small = packedTub(T.GUTTED_FISH, { 0.4, 0.8 })
T.startTub(small, "fish", T.getLedger())
hours = hours + 12
T.updateTub(small, tubWeather(15), hours)
check("a batch of small fish is half done in 12 hours", near(tubShare(small), 0.5))
hours = hours + 12
T.updateTub(small, tubWeather(15), hours)
check("and done in a day", small.stage == "Done")

check("the cure's speed: full from 2 C, half at -5, a quarter from -10", T.tubCureRate(2) == 1 and T.tubCureRate(20) == 1
    and near(T.tubCureRate(-5), 0.5) and near(T.tubCureRate(-10), 0.25) and near(T.tubCureRate(-30), 0.25))
local frozen = packedTub(T.GUTTED_FISH, { 0.4, 0.8 })
T.startTub(frozen, "fish", T.getLedger())
hours = hours + 24
local tubLedger = tubWeather(-5)
T.updateTub(frozen, tubLedger, hours)
check("a day at -5 C is half a day's cure", near(tubShare(frozen), 0.5))
local frozenStatus = T.pressStatus(frozen, tubLedger)
check("its popup counts the rest at that speed", near(frozenStatus.hoursLeft, 24) and near(frozenStatus.rate, 0.5))
local status = T.pressStatus({ tubDone = 6, pressHours = 24 }, T.newLedger(0))
check("the popup says a small batch's own time left", near(status.hoursLeft, 18) and near(status.progress, 0.25))

-- A warm cure: above 20 C a quarter of raw fish's rate at 10 C, and as much again for each 10 degrees more
local function warmCure(season, cureHours)
    local ledger = T.newLedger(0)
    ledger.seasonTemperature = season
    T.advance(ledger, cureHours, { temperature = season, humidity = 0.4, precipitation = 0 })
    return T.cureSpoiled({ place = "Covered", lastWarmCure = 0 }, ledger), ledger
end
check("a cool cure loses nothing", warmCure(18, 48) == 0)
check("21 C for a day costs about 14%", near(warmCure(21, 24), 1.1 * 24 * T.WARM_CURE_SHARE / T.RAW_SPOIL_HOURS))
local hotCure, hotLedger = warmCure(25, 48)
check("25 C for two days, 37.5%", near(hotCure, 0.375) and hotLedger.warmCureOn)
check("the tub's popup shows it", near(T.pressStatus({ place = "Covered", tubDone = 48, pressHours = 48, lastWarmCure = 0 }, hotLedger).spoiled, 0.375))
check("a press from before counts from now", T.cureSpoiled({}, hotLedger) == 0)
-- The long cure wants the cold: above a 10 C season it spoils in step, rotten in a leg's 21 days at 15 C.
local function longCure(season, cureHours)
    local ledger = T.newLedger(0)
    ledger.seasonTemperature = season
    T.advance(ledger, cureHours, { temperature = season, humidity = 0.3, precipitation = 0 })
    return T.cureSpoiled({ place = "Covered", lastWarmCure = 0, countryCure = true, lastLongCureSpoil = 0 }, ledger), ledger, T.cureSpoiled({ place = "Covered", lastWarmCure = 0 }, ledger)
end
local coolLong, coolLedger = longCure(10, 504)
check("a long cure at 10 C loses nothing", coolLong == 0 and not coolLedger.longCureSpoilOn)
local mildLeg, mildLedger, mildShort = longCure(12, 504)
check("a leg at 12 C loses two fifths, cuts a fifth, the short cure nothing", near(mildLeg, 0.4) and near(longCure(12, 240), 0.4 * 240 / 504)
    and mildShort == 0 and mildLedger.longCureSpoilOn)
check("a leg at 15 C rots in the tub, cuts lose about half", near(longCure(15, 504), 1) and near(longCure(15, 240), 240 / 504))
check("the tub's popup says a long cure is spoiling, and that it is the long cure (\"long\"); a short one not", T.pressStatus({ place = "Covered", tubDone = 100, pressHours = 504, lastWarmCure = 0, countryCure = true, lastLongCureSpoil = 0 }, mildLedger).spoiling == "long"
    and not T.pressStatus({ place = "Covered", tubDone = 48, pressHours = 48, lastWarmCure = 0 }, mildLedger).spoiling)
local hotTub = packedTub(T.GUTTED_FISH, { 1 })
T.startTub(hotTub, "fish", T.newLedger(0))
hotTub.lastWarmCure, hotTub.lastTubCure, hotTub.place = 0, 0, "Covered"
T.updateTub(hotTub, hotLedger, hours)
check("a warm batch ends with what the cure took", hotTub.stage == "Done" and near(hotTub.spoiled, 0.375))
T.unsealTub(hotTub)
local hotFish = T.curedFromTub(T.takeFromTub(hotTub), hours)
check("its cured fish carries it", hotFish.fullType == T.PRESSED_FISH and near(hotFish:getModData().cureSpoiled, 0.375) and near(hotFish.age, 120 * 0.375))
check("the last piece out empties the tub", T.tubStage(hotTub) == "Empty")
local waited = packedTub(T.GUTTED_FISH, { 1 })
waited.stage, waited.method, waited.spoiled, waited.doneHour = "Done", "fish", 0, hours - 48
T.unsealTub(waited)
check("a cured piece left waiting in the tub has aged as lying out", near(T.curedFromTub(T.takeFromTub(waited), hours).age, 2))
local warm = newFood("TraditionalPreservationFishMeat.SaltPressedFish", { ActualWeight = 1 })
warm:getModData().cureSpoiled = 0.4
local _, warmPiece = hang(warm)
check("a hung piece starts with what its cure took", near(warmPiece.state.spoiled, 0.4))
ModData.tables = {}
end

-- The tub
check("a tub takes fish up to its capacity", T.hasRoom(T.TUB_CAPACITY, T.TUB_CAPACITY - 1, 1))
check("and no more", not T.hasRoom(T.TUB_CAPACITY, T.TUB_CAPACITY - 0.5, 1))
check("a fish over the capacity never fits", not T.hasRoom(T.TUB_CAPACITY, 0, T.TUB_CAPACITY + 1))

-- The right fish for each station
check("a frame takes pressed fish", T.fishRefusal("TraditionalPreservationFishMeat.SaltPressedFish") == nil)
check("but not raw fish", T.fishRefusal("Base.Walleye") == "IGUI_TraditionalPreservationFishMeat_NeedsPressed")

-- The frame
check("a full frame is 20 weight", T.STACK_WEIGHT * T.MAX_STACKS == 20)
check("every station finds its hanger, either way round", T.hangerFor(103) == T.HANGERS[102] and T.hangerFor(105) == T.HANGERS[104] and T.hangerFor(106) == T.HANGERS[106])
check("a tub has none", T.hangerFor(0) == nil and T.hangerFor(5) == nil)
check("the Smokehouse (TP Core's) has its own hanger, closed", T.CHAMBER_HANGER.closed and T.hangerFor(856) == nil)
check("gutted fish hang in the open, under an open roof or in a room (a shut one waits for a window)",
    T.coldRefusal("Open") == nil and T.coldRefusal("Covered") == nil and T.coldRefusal("AiredRoom") == nil
    and T.coldRefusal("Sheltered") == nil)
check("not in a basement or the Smokehouse", T.coldRefusal("Basement") == "IGUI_TraditionalPreservationFishMeat_NoColdIndoors"
    and T.coldRefusal("Smokehouse") == "IGUI_TraditionalPreservationFishMeat_NoColdIndoors")
IsoFlagType = IsoFlagType or {}
-- A tiny map: squares by "x,y", each with the sprites standing on it.
local grid = {}
local function gridSquare(x, y, sprites)
    local s = { x = x, y = y, sprites = sprites or {} }
    function s:getX() return self.x end
    function s:getY() return self.y end
    function s:getZ() return 0 end
    function s:isInARoom() return self.inRoom end
    H.shutRoom(s)
    function s:getProperties() return { has = function() return false end } end
    function s:getObjects()
        local objects = {}
        for i, name in ipairs(self.sprites) do
            objects[i] = { getSprite = function() return { getName = function() return name end,
                getProperties = function() return { has = function() return true end } end } end }
        end
        return { size = function() return #objects end, get = function(_, i) return objects[i + 1] end }
    end
    grid[x .. "," .. y] = s
    return s
end
getCell = function() return { getGridSquare = function(_, x, y) return grid[x .. "," .. y] end } end
local function building(square, spriteName)
    return { square = square, tileInfo = spriteName and { getSpriteName = function() return spriteName end } }
end
local outside, inside = gridSquare(0, 0), gridSquare(10, 10)
inside.inRoom = true
-- TP Core's Smokehouse facing S, its door's tile at 20,20: nothing goes up on 20,21, and its door needs that tile free.
local CHAMBER_DOOR = require("TraditionalPreservationCore/Tiles").CHAMBERS[2]
gridSquare(20, 20, { CHAMBER_DOOR })
check("the beams go up in a room or out of one, but not in front of a door", T.doorFree(building(inside))
    and T.doorFree(building(outside)) and not T.doorFree(building(gridSquare(20, 21))) and T.doorFree(building(gridSquare(21, 20))))
gridSquare(30, 31, { "a crate" })
check("the Smokehouse's door needs its front free", not T.doorFree(building(gridSquare(30, 30), CHAMBER_DOOR))
    and T.doorFree(building(gridSquare(31, 30), CHAMBER_DOOR)))
-- The racks are TP Core's (0.1.85): the beams build with Core's doorFits, the same rule as doorFree (Doors.fits).
local CORE_SCRIPTS = (os.getenv("TPCORE") or "../TraditionalPreservationCore") .. "/42/media/scripts/entities/"
for name, rule in pairs({ Medium = "doorFits", Large = "doorFits" }) do
    local entity = io.open(CORE_SCRIPTS .. "entity_Drying_Beam_" .. name .. ".txt"):read("*a")
    check(name .. " beam: " .. rule, entity:find("OnIsValid = TraditionalPreservationCore." .. rule .. ",", 1, true) ~= nil)
end
do
    local Tiles = require "TraditionalPreservationFishMeat/Tiles"
    local CoreTiles = require "TraditionalPreservationCore/Tiles"
    local medium, large = CoreTiles.RACK_SPRITES[3], CoreTiles.RACK_SPRITES[5]
    local kept = {}
    for _, name in ipairs(require("TraditionalPreservationCore/Rack").SPRITES) do kept[name] = true end
    check("no beam is kept out of rooms (the Smokehouse is TP Core's); both keep doors free", Tiles.OUTDOOR == nil
        and kept[medium] and kept[large])
end
-- The Salting Tub is TP Core's (0.1.82), the frame too (0.1.85): their entities are there.
for file, folder in pairs({ Drying_Frame = CORE_SCRIPTS, Salting_Tub = CORE_SCRIPTS,
        Stockfish_Pallet = "42/media/scripts/entities/" }) do
    check(file .. ": the frame, tub and pallet only mind the doors",
        io.open(folder .. "entity_" .. file .. ".txt"):read("*a"):find("OnIsValid = TraditionalPreservationCore.doorFits,", 1, true) ~= nil)
end
check("sprites below the first sheet's end are on it", T.spriteName(407) == "traditionalpreservationfishmeat_01_407")
check("the rest are on the second", T.spriteName(408) == "traditionalpreservationfishmeat_02_0" and T.spriteName(711) == "traditionalpreservationfishmeat_02_303")
for _, index in ipairs({ 0, 7, 407, 408, 411, 711 }) do
    check("sprite " .. index .. " reads back", T.spriteIndex(T.spriteName(index)) == index)
end
check("other mods' sprites aren't ours", T.spriteIndex("carpentry_02_122") == nil and T.spriteIndex(nil) == nil)

-- The game drops the whole tile file if a sheet has too many tiles, and every station with it.
local tiles = io.open("42/media/traditionalpreservationfishmeat.tiles", "rb"):read("*a")
local function u32(at)
    local a, b, c, d = tiles:byte(at, at + 3)
    return a + b * 256 + c * 65536 + d * 16777216
end
check("the tile file has both sheets (the third went with the stacks, 0.4.76)", u32(9) == 2)
local sheetCount = u32(13 + #"traditionalpreservationfishmeat_01\ntraditionalpreservationfishmeat_01.png\n" + 12)
check("the first sheet ends where the sprites say", sheetCount == T.FIRST_SHEET_SIZE and sheetCount <= 512)

-- Drying
local shared = T.getLedger()
local dryRack, dry = hang(newFood("TraditionalPreservationFishMeat.SaltPressedFish", { ActualWeight = 1 }))
hours = hours + T.DRY_HOURS / 2
T.advance(shared, hours, MILD)
step(dryRack)
check("half the time in good weather is half dry", near(T.pieceProgress(dry), 0.5))

step(dryRack)
check("updating twice doesn't count twice", near(T.pieceProgress(dry), 0.5))

hours = hours + 1
T.advance(shared, hours, MILD)
local afterRoof = dry.state.dried
step(dryRack, "Sheltered")
check("a frame in a shut room dries nothing", near(dry.state.dried - afterRoof, 0))

hours = hours + 1
T.advance(shared, hours, MILD)
local afterCover = dry.state.dried
step(dryRack, "Covered")
check("an open shed dries as the open air", near(dry.state.dried - afterCover, 1))

hours = hours + 1000
T.advance(shared, hours, MILD)
step(dryRack)
check("time unloaded counts, and stops at done", T.pieceProgress(dry) == 1 and T.pieceDone(dry))
check("dried fish remembers its piece's clock", T.rackOutput(dry, hours):getModData().stackId == dry.state.stackId)

-- Sandbox options
SandboxVars = { TraditionalPreservationFishMeat = { DryDays = 24, MaxDryDays = 48, Spoilage = 4 } }
T.applySandbox()
check("salt drying days set salt drying alone", T.DRY_HOURS == 576 and T.COLD_DRY_HOURS == 768)
check("the slowest days set the lowest rate", near(T.MIN_DRY_RATE, 0.5))
check("harsh spoilage halves the limits", T.RAW_SPOIL_HOURS == 24 and T.SALT_SPOIL_HOURS == 240)
check("the under-salted and the long cure's too", T.UNDER_CURE_HOURS == 336 and T.LONG_CURE_ROT_HOURS == 252
    and near(T.underCureRate(10) * 336, 1))
check("and meat dry curing too warm: harsh, twice as fast", T.HANG_WARM_ROT_HOURS == 84 and near(T.hangWarmRate(30) * 84, 1))
SandboxVars.TraditionalPreservationFishMeat = { ColdDryDays = 90, MatureDays = 30, PressDays = 4 }
T.applySandbox()
check("stockfish drying has its own days", T.COLD_DRY_HOURS == 2160)
check("and maturing", T.MATURE_DAYS == 30)
check("press days set the big fish's time, small fish half of it", T.PRESS_HOURS == 96 and T.PRESS_MIN_HOURS == 48
    and T.pressHours(5) == 96 and T.pressHours(0.5) == 48)
SandboxVars.TraditionalPreservationFishMeat = { DryDays = 30, MaxDryDays = 10, Spoilage = 1 }
T.applySandbox()
check("the slowest can't beat the fastest", T.MIN_DRY_RATE == 1)
check("spoilage can be turned off", T.RAW_SPOIL_HOURS == math.huge and T.SALT_SPOIL_HOURS == math.huge and T.FREEZE_DAMAGE_HOURS == math.huge and T.WET_DAMAGE_HOURS == math.huge
    and T.hangWarmRate(30) == 0)
do
    local off = T.newLedger(0)
    off.seasonTemperature = 25
    T.advance(off, 500, { temperature = 25, humidity = 0.3, precipitation = 0 })
    check("off, Corned meat in the shed and a warm long cure lose nothing", T.underCureRate(25) == 0 and off.underCure == 0
        and off.underCureBanked == 0 and off.underCureBasement == 0 and off.longCureSpoil == 0
        and T.cureSpoiled({ place = "Covered", lastWarmCure = 0, countryCure = true, lastLongCureSpoil = 0 }, off) == 0)
end
SandboxVars.TraditionalPreservationFishMeat = { DryDays = 30, MaxDryDays = 10, Spoilage = 9 }
check("a spoilage value out of range loads as normal", pcall(T.applySandbox) and T.RAW_SPOIL_HOURS == 48 and T.SALT_SPOIL_HOURS == 480)
SandboxVars.TraditionalPreservationFishMeat = { DryDays = 12, MaxDryDays = 27, ColdDryDays = 32, MatureDays = 60, PressDays = 2, Spoilage = 3 }
T.applySandbox()
check("the defaults put it all back", T.DRY_HOURS == 288 and T.COLD_DRY_HOURS == 768 and T.MATURE_DAYS == 60
    and T.PRESS_HOURS == 48 and T.PRESS_MIN_HOURS == 24 and T.RAW_SPOIL_HOURS == 48 and T.SALT_SPOIL_HOURS == 480
    and T.UNDER_CURE_HOURS == 672 and T.LONG_CURE_ROT_HOURS == 504 and T.HANG_WARM_ROT_HOURS == 168)
SandboxVars = nil

-- What a stack's popup reports
local readings = T.newLedger(0)
T.advance(readings, 1, { temperature = 0, humidity = 0.2, precipitation = 0 })
local coldNow = T.stackStatus(true, { dried = 192 }, readings)
check("cold fish dries at full rate in the cold", coldNow.rate == 1 and near(coldNow.hoursLeft, 576) and near(coldNow.progress, 0.25))
local saltNow = T.stackStatus(false, { dried = 144 }, readings)
check("salt fish goes by its own rate", near(saltNow.rate, T.MIN_DRY_RATE) and near(saltNow.hoursLeft, 144 / T.MIN_DRY_RATE))
check("a shut room stops both until a window opens", T.stackStatus(true, { place = "Sheltered" }, readings).reason == "Shut"
    and T.stackStatus(false, { place = "Sheltered" }, readings).reason == "Shut")
check("still air below ground stops cold drying but not salt", T.stackStatus(true, { place = "Basement" }, readings).reason == "Roof"
    and T.stackStatus(false, { place = "Basement" }, readings).reason == nil)
check("an aired room dries both", T.stackStatus(true, { place = "AiredRoom" }, readings).reason == nil
    and T.stackStatus(false, { place = "AiredRoom" }, readings).reason == nil)
local rained = T.newLedger(0)
T.advance(rained, 1, { temperature = 3, humidity = 0.3, precipitation = 1 })
check("rain pauses both", T.stackStatus(true, {}, rained).reason == "Rain" and T.stackStatus(false, {}, rained).reason == "Rain" and T.stackStatus(true, {}, rained).hoursLeft == nil)
local shedCold, shedSalt = T.stackStatus(true, { place = "Covered" }, rained), T.stackStatus(false, { place = "Covered" }, rained)
check("an open shed keeps the rain off both", shedCold.reason == nil and near(shedCold.rate, T.coldRate(3) * T.windRate(nil) * T.COVERED_COLD_RATE)
    and shedSalt.reason == nil and shedSalt.rate > 0)
local hot = T.newLedger(0)
hot.seasonTemperature, hot.seasonHumidity = 25, 0.6
T.advance(hot, 1, { temperature = 25, humidity = 0.6, precipitation = 0 })
check("a warm season stops cold drying and warns", T.stackStatus(true, {}, hot).reason == "TooWarm" and T.stackStatus(true, {}, hot).spoiling)
check("a muggy one warns for salt fish in still air (the Smokehouse), not in moving air",
    T.stackStatus(false, { place = "Smokehouse" }, hot).spoiling and not T.stackStatus(false, {}, hot).spoiling
    and not T.stackStatus(false, { place = "Covered" }, hot).spoiling and not T.stackStatus(false, { place = "AiredRoom" }, hot).spoiling)
-- Unsalted fish spoils by its place's temperature (its step), so its popup warns by the same.
local coolDay = { rawSpoilOn = false, rawSpoilRoomOn = true, temperature = 5 }
check("a cold stack warns by its place: a stuffy shut room by the room's, the open air by the hour's",
    T.stackStatus(true, { place = "Sheltered" }, coolDay).spoiling and not T.stackStatus(true, {}, coolDay).spoiling)
check("a fresh ledger is safe to read", T.stackStatus(false, {}, T.newLedger(0)).rate == 0)
local heatWave = T.newLedger(0)
T.advance(heatWave, 1, { temperature = 30, humidity = 0.3, precipitation = 0 })
check("hot sun warns for fresh salt fish in the open", T.stackStatus(false, { dried = 0 }, heatWave).scorching)
check("not in the shade, nor once it is half dry", not T.stackStatus(false, { place = "Covered", dried = 0 }, heatWave).scorching
    and not T.stackStatus(false, { place = "Sheltered", dried = 0 }, heatWave).scorching and not T.stackStatus(false, { dried = T.DRY_HOURS / 2 }, heatWave).scorching)
check("the popup says too hot only in the open", T.temperatureWord(false, 30, true) == "IGUI_TraditionalPreservationFishMeat_TempHot" and T.temperatureWord(false, 30, false) == "IGUI_TraditionalPreservationFishMeat_TempGoodWarm")
check("frost words for cold fish", T.temperatureWord(true, -2) == "IGUI_TraditionalPreservationFishMeat_TempFrost" and T.temperatureWord(true, -8) == "IGUI_TraditionalPreservationFishMeat_TempHardFrost")
check("the words fit the method", T.temperatureWord(true, 2) == "IGUI_TraditionalPreservationFishMeat_TempGoodCold" and T.temperatureWord(false, 25) == "IGUI_TraditionalPreservationFishMeat_TempGoodWarm" and T.temperatureWord(true, 25) == "IGUI_TraditionalPreservationFishMeat_TempTooWarm")

-- Limits on how long drying takes
local slowest = T.newLedger(0)
T.advance(slowest, 100, { temperature = -5, humidity = 1, precipitation = 0 })
check("the worst dry weather still gives the slowest rate", near(slowest.open, 100 * T.MIN_DRY_RATE) and near(slowest.sheltered, 100 * T.MIN_DRY_RATE))
check("which is about 30 days at most", T.DRY_HOURS / T.MIN_DRY_RATE / 24 <= 30)
local frosted = T.newLedger(0)
T.advance(frosted, 1, { temperature = -5, humidity = 0.3, precipitation = 1, isSnow = true })
T.advance(frosted, 1000, { temperature = -5, humidity = 0.3, precipitation = 0 })
check("a frame still dries off in a hard frost", frosted.wetness == 0)

-- Cold drying
check("full rate from freezing to 5 C", T.coldRate(0) == 1 and T.coldRate(5) == 1)
check("slower in frost, slowest in hard frost", near(T.coldRate(-2.5), 0.9) and near(T.coldRate(-5), T.FROST_RATE) and T.coldRate(-15) == T.HARD_FROST_RATE)
check("slower near the limit", near(T.coldRate(10), T.COLD_MIN_RATE))
check("stops above the limit", T.coldRate(11) == 0)
local snowfall = T.newLedger(0)
T.advance(snowfall, 1, { temperature = -2, humidity = 0.3, precipitation = 1, isSnow = true })
check("snow doesn't stop it", near(snowfall.cold, T.coldRate(-2)) and snowfall.open == 0 and snowfall.coldWetness == 0)
local rainfall = T.newLedger(0)
T.advance(rainfall, 1, { temperature = 3, humidity = 0.3, precipitation = 1 })
check("rain does", rainfall.cold == 0 and rainfall.coldWetness > 0)
T.advance(rainfall, 2, { temperature = 3, humidity = 0.3, precipitation = 0 })
check("and the fish has to dry off first", rainfall.cold == 0 and rainfall.coldWet == 2)
T.advance(rainfall, 100, { temperature = 3, humidity = 0.3, precipitation = 0 })
check("then it dries again", rainfall.coldWetness == 0 and rainfall.cold > 0)

-- Wind
check("still air halves it", T.windRate(0) == T.CALM_RATE)
check("a good breeze beats full speed", near(T.windRate(T.WIND_GOOD), T.WINDY_RATE) and near(T.windRate(1), T.WINDY_RATE))
check("in between it rises", near(T.windRate(T.WIND_GOOD / 2), (T.CALM_RATE + T.WINDY_RATE) / 2))
check("no reading leaves it alone", T.windRate(nil) == 1)
local windy = T.newLedger(0)
T.advance(windy, 10, { temperature = 2, humidity = 0.3, precipitation = 0, wind = 0 })
check("wind sets the cold rate", near(windy.cold, 10 * T.CALM_RATE) and windy.wind == 0)
check("the words for the wind", T.windWord(0.05) == "IGUI_TraditionalPreservationFishMeat_WindCalm"
    and T.windWord(0.2) == "IGUI_TraditionalPreservationFishMeat_WindLight" and T.windWord(0.5) == "IGUI_TraditionalPreservationFishMeat_WindGood")
local frosty = T.newLedger(0)
T.advance(frosty, 5, { temperature = -8, humidity = 0.3, precipitation = 0 })
check("hard frost is counted", frosty.hardFrost == 5 and frosty.coldWet == 0)

-- A gutted fish hung alone, from a fresh ledger: its rack, the piece and the ledger.
local function coldStack()
    ModData.tables = {}
    hours = 0
    local rack, piece = hang(newFood(T.GUTTED_FISH, { ActualWeight = 1 }))
    return rack, piece, T.getLedger()
end

local WINTER = { temperature = 0, humidity = 0.2, precipitation = 0 }
local winterRack, winterStack, winter = coldStack()
winter.seasonTemperature = 0
hours = T.COLD_DRY_HOURS / 2
T.advance(winter, hours, WINTER)
step(winterRack)
check("half the time in winter is half dry", near(T.pieceProgress(winterStack), 0.5) and winterStack.state.spoiled == 0)

local mildRack, mildStack, mild = coldStack()
mild.seasonTemperature, mild.threeDayTemperature = 0, 0
for hour = 1, 12 do
    hours = hour
    T.advance(mild, hours, { temperature = 15, humidity = 0.2, precipitation = 0 })
end
step(mildRack)
check("twelve warm hours in winter spoil an open piece and a roofed one (the hour's air), not one in a shut room (its mean)",
    mildStack.state.spoiled > 0 and mild.rawSpoil > 0 and mild.rawSpoilRoom == 0)

local warmRack, warmStack, warm = coldStack()
warm.seasonTemperature = 20
hours = T.RAW_SPOIL_HOURS
T.advance(warm, hours, { temperature = 20, humidity = 0.4, precipitation = 0 })
step(warmRack)
check("a warm season rots it early", warmStack.state.spoiled >= 1 and T.pieceProgress(warmStack) == 1 and T.pieceDone(warmStack))

local roofedRack, roofedStack, roofed = coldStack()
roofed.seasonTemperature = 0
hours = 10
T.advance(roofed, hours, WINTER)
step(roofedRack, "Sheltered")
check("indoors stops cold drying", roofedStack.state.dried == 0)

local shedRack, shedStack, shedLedger = coldStack()
shedLedger.seasonTemperature = 0
hours = 10
T.advance(shedLedger, hours, WINTER)
step(shedRack, "Covered")
check("an open shed dries cold fish at three quarters", near(shedStack.state.dried, shedLedger.cold * T.COVERED_COLD_RATE) and shedStack.state.dried > 0)

-- Early frost and wet add to the spoilage, the more the wetter the fish
local function coldStep(dried, totals, sheltered, covered)
    local ledger = T.newLedger(0)
    local modData = { dried = dried, spoiled = 0, lastCold = 0, lastRawSpoil = 0, lastRawSpoilRoom = 0, lastHardFrost = 0, lastColdWet = 0,
        place = covered and "Covered" or sheltered and "Sheltered" or nil }
    for key, total in pairs(totals) do ledger[key] = total end
    T.coldStep(modData, ledger)
    return modData
end
check("hard frost on a fresh stack", near(coldStep(0, { hardFrost = 36 }).spoiled, T.FREEZE_DAMAGE / 2))
check("less once it has dried a little", near(coldStep(T.COLD_DRY_HOURS * 0.2, { hardFrost = 36 }).spoiled, T.FREEZE_DAMAGE / 2 * 0.8))
check("none once it is under way", coldStep(T.COLD_DRY_HOURS * 0.3, { hardFrost = 36 }).spoiled == 0)
check("frost alone never rots it", coldStep(0, { hardFrost = 1000 }).spoiled == T.DAMAGE_CAP)
check("lying wet early harms it", near(coldStep(0, { coldWet = 48 }).spoiled, T.WET_DAMAGE))
check("but not once it has a dry skin", coldStep(T.COLD_DRY_HOURS * 0.3, { coldWet = 48 }).spoiled == 0)
check("a roof keeps the rain off", coldStep(0, { coldWet = 48 }, true).spoiled == 0 and coldStep(0, { coldWet = 48 }, nil, true).spoiled == 0)
check("frost and wet together stop at the cap", coldStep(0, { hardFrost = 150, coldWet = 150 }).spoiled == T.DAMAGE_CAP)
check("rot weighs by how wet it still is, squared (the skin, step I)", near(coldStep(T.COLD_DRY_HOURS * 0.5,
    { rawSpoil = T.RAW_SPOIL_HOURS }).spoiled, 0.25) and near(coldStep(T.COLD_DRY_HOURS * 0.9, { rawSpoil = T.RAW_SPOIL_HOURS },
    nil, true).spoiled, 0.01))
check("and still rots a fresh stack, each place by its own total", near(coldStep(0, { rawSpoil = T.RAW_SPOIL_HOURS }).spoiled, 1)
    and coldStep(0, { rawSpoilRoom = T.RAW_SPOIL_HOURS }).spoiled == 0
    and near(coldStep(0, { rawSpoilRoom = T.RAW_SPOIL_HOURS }, true).spoiled, 1))
local older = { dried = 0, spoiled = 0, lastCold = 0, lastRawSpoil = 0 }
local olderLedger = T.newLedger(0)
olderLedger.hardFrost, olderLedger.coldWet = 500, 500
T.coldStep(older, olderLedger)
check("a cold stack from an older version starts counting frost and wet now", older.spoiled == 0 and older.lastHardFrost == 500)

-- Salt fish in summer, in the still air of the Smokehouse with the fire out (hot sun has its own checks below)
local function saltStack(season, humidity, place)
    ModData.tables = {}
    hours = 0
    place = place or "Smokehouse"
    local rack, piece = hang(newFood(T.PRESSED_FISH, { ActualWeight = 1 }), place)
    local ledger = T.getLedger()
    ledger.seasonTemperature, ledger.seasonHumidity = season, humidity
    hours = T.SALT_SPOIL_HOURS / 2
    T.advance(ledger, hours, { temperature = season, humidity = humidity, precipitation = 0 })
    step(rack, place)
    return piece.state
end
check("a cool season leaves salt fish alone", saltStack(15, 0.6).spoiled == 0)
check("so does a hot dry one", saltStack(28, 0.2).spoiled == 0)
check("a hot muggy one takes half its keeping", near(saltStack(28, 0.6).spoiled, 0.5))
check("but not in moving air: under a roof or in an aired room", saltStack(28, 0.6, "Covered").spoiled == 0
    and saltStack(28, 0.6, "AiredRoom").spoiled == 0)

-- Hot sun on fresh salt fish
local function saltStep(dried, heat, place)
    local ledger = T.newLedger(0)
    ledger.heat = heat
    local modData = { dried = dried, spoiled = 0, lastOpen = 0, lastSheltered = 0, lastCovered = 0, lastSaltSpoil = 0, lastHeat = 0 }
    modData.place = ({ covered = "Covered", sheltered = "Sheltered" })[place]
    T.saltStep(modData, ledger)
    return modData
end
check("a day of hot sun on a fresh stack", near(saltStep(0, 24).spoiled, T.HEAT_DAMAGE))
check("less once it has dried a little", near(saltStep(T.DRY_HOURS * 0.4, 24).spoiled, T.HEAT_DAMAGE * 0.6))
check("none once it is half dry", saltStep(T.DRY_HOURS * 0.5, 24).spoiled == 0)
check("none in the shade", saltStep(0, 24, "covered").spoiled == 0 and saltStep(0, 24, "sheltered").spoiled == 0)
check("heat alone stops at the cap", saltStep(0, 10000).spoiled == T.DAMAGE_CAP)
local heatLedger = T.newLedger(0)
T.advance(heatLedger, 5, { temperature = 30, humidity = 0.3, precipitation = 0 })
T.advance(heatLedger, 10, { temperature = 24, humidity = 0.3, precipitation = 0 })
check("the ledger counts hours above 25 C", heatLedger.heat == 5)

local oldSave = { dried = 10, spoiled = 0, lastOpen = 0, lastSheltered = 0 }
T.saltStep(oldSave, T.getLedger())
check("a clock with no marks yet counts from now and carries on", oldSave.spoiled == 0 and oldSave.lastHeat ~= nil)

ModData.tables = { [T.MOD_DATA_KEY] = { lastHour = 5, wetness = 0, open = 3, sheltered = 2 } }
local upgraded = T.getLedger()
check("a ledger missing totals gains them", upgraded.open == 3 and upgraded.cold == 0 and upgraded.rawSpoil == 0
    and upgraded.hardFrost == 0 and upgraded.coldWet == 0 and upgraded.coldWetness == 0
    and upgraded.covered == 0 and upgraded.coldCovered == 0 and upgraded.warmCure == 0 and upgraded.heat == 0)
ModData.tables = {}

-- What the season took shows on the finished fish
local function finished(spoiled)
    local _, piece = hang(newFood(T.PRESSED_FISH, { ActualWeight = 1 }))
    piece.state.spoiled, piece.doneHour = spoiled, hours
    return T.rackOutput(piece, hours)
end
check("a sound piece comes out fresh", finished(0).age == 0)
check("a part spoiled piece keeps for less", near(finished(0.25).age, 30))
check("a spoiled piece comes out rotten", finished(1).age == 180)

-- How a hanging fish looks
local seen, last = {}, 0
for step = 0, 99 do
    local stage = T.dryingStage(step / 100)
    check("the look only moves forward at " .. step .. "%", stage >= last and stage <= last + 1)
    seen[stage], last = true, stage
end
check("it passes through every running look: fresh, then half dry", seen[0] and seen[1] and not seen[2])
check("the last look waits for the finish", T.dryingStage(0.999) == T.DRYING_STAGES - 2)

-- Carrying a fish through the stages
local big = newFood("Base.Walleye", { Calories = 800, Proteins = 100, Lipids = 10, Carbohydrates = 4, BaseHunger = -0.6, HungChange = -0.6, ActualWeight = 8 })
big.displayName = "Big Walleye "
local small = newFood("Base.Bluegill", { Calories = 100, Proteins = 20, Lipids = 2, Carbohydrates = 1, BaseHunger = -0.1, HungChange = -0.1, ActualWeight = 1 })
small.displayName = "Small Bluegill "
local outBig = newFood("TraditionalPreservationFishMeat.SaltDriedFish", {})
local outSmall = newFood("TraditionalPreservationFishMeat.SaltDriedFish", {})
T.onCreateCured(newRecipeData(0, { big, small }, { outBig, outSmall }))
check("each fish keeps its own size", near(outBig.values.Calories, 720) and near(outSmall.values.Calories, 90))
check("drying takes most of the weight", near(outBig.values.ActualWeight, 3.6) and outBig.customWeight)
check("each fish keeps its own name", outBig.name == "Big Walleye (Salt Dried)" and outSmall.name == "Small Bluegill (Salt Dried)" and outBig.customName)
check("hunger shrinks with it", near(outBig.values.BaseHunger, -0.42) and near(outBig.values.HungChange, -0.42))

local whole = { Calories = 800, BaseHunger = -0.6, ActualWeight = 8 }
local item = newFood("Base.Walleye", whole)
item.displayName = "Medium Walleye "
for _, stage in ipairs({ "SaltPressedFish", "SaltDriedFish", "SoakedSaltFish" }) do
    local nextItem = newFood("TraditionalPreservationFishMeat." .. stage, {})
    T.carry(item, nextItem)
    item = nextItem
    if stage == "SaltPressedFish" then
        check("pressed fish keeps the walleye's icon", item.modelIndex == 6)
        check("the name follows the fish", item.name == "Medium Walleye (Salt Cured)")
        check("pressing takes 7 to 12 percent", keptShare >= 0.88 and keptShare <= 0.93 and near(item.values.ActualWeight, 8 * keptShare))
    end
end
check("the species survives every stage", item.name == "Medium Walleye (Soaked, Salt Dried)")
check("the fish's icon lasts to the end", item.modelIndex == 6)

-- A part-eaten fish stays part-eaten. The engine has already scaled its calories.
local bitten = newFood("Base.BlackCrappie", { Calories = 50, BaseHunger = -0.2, HungChange = -0.1, ActualWeight = 1 })
local bittenPacked = newFood("TraditionalPreservationFishMeat.SaltPressedFish", {})
T.carry(bitten, bittenPacked)
check("a part-eaten fish doesn't grow back", near(bittenPacked.values.HungChange, -0.1) and near(bittenPacked.values.BaseHunger, -0.2))
check("and keeps what's left of its calories", bittenPacked.values.Calories == 50)

-- Slicing
local function through(source, stage)
    local nextItem = newFood("TraditionalPreservationFishMeat." .. stage, {})
    T.carry(source, nextItem)
    return nextItem
end
local function slice(source, stage)
    local one, two = newFood("TraditionalPreservationFishMeat." .. stage, {}), newFood("TraditionalPreservationFishMeat." .. stage, {})
    T.onCreateSliced(newRecipeData(0, { source }, { one, two }))
    return one, two
end
local bass = newFood("Base.Walleye", { Calories = 800, Proteins = 40, Lipids = 8, Carbohydrates = 2, BaseHunger = -0.6, HungChange = -0.6, ActualWeight = 3 })
bass.displayName = "Medium Walleye "
local packedBass = bass
local pressedBass = through(packedBass, "SaltPressedFish")
check("a fish that could be cut still can be", T.canSlice(pressedBass))
local driedBass = through(pressedBass, "SaltDriedFish")
local soakedBass = through(driedBass, "SoakedSaltFish")
check("through every stage", T.canSlice(pressedBass) and T.canSlice(driedBass) and T.canSlice(soakedBass))

local tiny = newFood("Base.BlackCrappie", { BaseHunger = -0.1, HungChange = -0.1, ActualWeight = 0.6 })
check("a fish too small to slice stays that way", not T.canSlice(through(tiny, "SaltPressedFish")))
local fillet = newFood("Base.FishFillet", { BaseHunger = -0.2, HungChange = -0.2, ActualWeight = 2 })
check("a fillet can't be cut again", not T.canSlice(through(fillet, "SaltPressedFish")))
check("nor can salmon", not T.canSlice(through(newFood("Base.Salmon", { ActualWeight = 2 }), "SaltPressedFish")))
check("the knife passes", T.canSlice(newFood("Base.HuntingKnife", {})))

local one, two = slice(pressedBass, "SaltPressedFish")
check("each fillet gets half the food", near(one.values.Calories, 400) and near(two.values.Proteins, 20) and near(one.values.HungChange, -0.3))
check("and half the weight, as a cured fish has no guts to lose", near(one.values.ActualWeight, pressedBass.values.ActualWeight / 2))
check("it stays at its stage", one.name == "Fish Fillet (Salt Cured)" and one.customName)
check("it shows the fillet icon", one.modelIndex == 0)
check("it can't be cut again", not T.canSlice(one))
check("and carries on through the stages", through(one, "SaltDriedFish").name == "Fish Fillet (Salt Dried)")
local driedOne = slice(driedBass, "SaltDriedFish")
check("dried fillets show the fillet icon too", driedOne.modelIndex == 0)

local stranger = newFood("OtherMod.Fish", {})
check("a fish from another mod has no icon to keep", T.iconIndex(stranger) == -1)

-- The script's icons have to line up with FISH_ICONS, or a fish shows another's icon.
local script = io.open("42/media/scripts/TraditionalPreservationFishMeat.txt"):read("*a")
local vanillaIcons = {
    ["Base.FishFillet"] = "FishFillet", ["Base.Salmon"] = "Salmon", ["Base.LargemouthBass"] = "Fish_BassLargemouth",
    ["Base.SmallmouthBass"] = "Fish_BassSmallmouth", ["Base.SpottedBass"] = "Fish_BassSpotted",
    ["Base.StripedBass"] = "Fish_BassStriped", ["Base.Walleye"] = "Fish_Walleye", ["Base.Sauger"] = "Fish_Sauger",
    ["Base.BlackCrappie"] = "Fish_CrappieBlack", ["Base.WhiteCrappie"] = "Fish_CrappieWhite",
    ["Base.Bluegill"] = "Fish_Bluegill", ["Base.RedearSunfish"] = "Fish_SunfishRedear",
    ["Base.GreenSunfish"] = "Fish_SunfishGreen", ["Base.BlueCatfish"] = "Fish_CatfishBlue",
    ["Base.ChannelCatfish"] = "Fish_CatfishChannel", ["Base.FlatheadCatfish"] = "Fish_CatfishFlathead",
    ["Base.Muskellunge"] = "Fish_Muskellunge", ["Base.WhiteBass"] = "Fish_BassWhite",
    ["Base.YellowPerch"] = "Fish_PerchYellow", ["Base.FreshwaterDrum"] = "Fish_DrumFreshwater",
    ["Base.AligatorGar"] = "Fish_GarAlligator", ["Base.Paddlefish"] = "Fish_Paddlefish",
}
check("nothing relies on IsWholeFoodItem", not script:find("flags%[[^%]]*IsWholeFoodItem"))
local function vanillaName(icon)
    local prefix, rest = icon:match("^(%a+)_(.+)$")
    if prefix and prefix ~= "Fish" then return rest end
    return icon
end
local lists = 0
for list in script:gmatch("IconsForTexture = ([^,]+),") do
    lists = lists + 1
    local position = 0
    for icon in list:gmatch("[^;]+") do
        position = position + 1
        local fullType = T.FISH_ICONS[(position - 1) % #T.FISH_ICONS + 1]
        local vanillaIcon = vanillaName(icon)
        check("icon " .. position .. " of list " .. lists, vanillaIcons[fullType] == vanillaIcon)
        if icon ~= vanillaIcon then
            local file = io.open("42/media/textures/Item_" .. icon .. ".png", "rb")
            check(icon .. " has its image", file ~= nil)
            if file then file:close() end
        end
    end
    check("the list covers every fish, once or three times", position == #T.FISH_ICONS or position == #T.FISH_ICONS * 3)
end
check("all nine stages have the list (Hot Smoked 5c, Cold Smoked 5d; Salt Packed gone 0.4.66)", lists == 9)

-- Each model list runs in the same order as the icons, and every model exists.
local models = io.open("42/media/scripts/TraditionalPreservationFishMeat_models.txt"):read("*a")
local modelLists = 0
for list in script:gmatch("WorldStaticModelsByIndex = ([^,]+),") do
    modelLists = modelLists + 1
    local position = 0
    for model in list:gmatch("[^;]+") do
        position = position + 1
        local name = model:gsub("^TraditionalPreservationFishMeat%.", "")
        if (position - 1) % #T.FISH_ICONS >= 2 then
            local icon = vanillaIcons[T.FISH_ICONS[(position - 1) % #T.FISH_ICONS + 1]]
            check(name .. " is in place", name:sub(-#icon - 1) == "_" .. icon)
            check(name .. " is defined", models:find("model " .. name .. "\n", 1, true) ~= nil)
            local file = io.open("42/media/textures/FishModels/" .. name .. ".png", "rb")
            check(name .. " has its texture", file ~= nil)
            if file then file:close() end
        else
            check(name .. " is defined", script:find("model " .. name .. "\n", 1, true) ~= nil)
        end
    end
    check("the model list covers every fish, once or three times", position == #T.FISH_ICONS or position == #T.FISH_ICONS * 3)
end
check("all nine stages have models (Hot Smoked 5c, Cold Smoked 5d; Salt Packed gone 0.4.66)", modelLists == 9)

local headBody = script:match("item FishHead\n    {(.-)\n    }")
check("a head spoils like fresh fish", headBody:find("DaysFresh = 3,", 1, true) and headBody:find("DaysTotallyRotten = 6,", 1, true))
check("and is a little unpleasant to eat", headBody:find("UnhappyChange = 5,", 1, true) ~= nil and not headBody:find("RemoveUnhappinessWhenCooked", 1, true))
check("no rack takes a head", T.fishRefusal("TraditionalPreservationFishMeat.FishHead") == T.REFUSALS.needsPressed)
-- Design decision: every stock, and the soups and stews made from them, starts at -10
-- unhappiness and -10 boredom, at hunger -5 (vanilla's soups and stews start at 0). A balance pass that changes them has to change this test, and only
-- as a deliberate design change.
do
local both = script .. io.open("42/media/scripts/TraditionalPreservationFishMeat_Meat.txt"):read("*a")
local STOCKS = { FishHead = { "PotOfFishHeadStock", "PotForgedFishHeadStock", 7 }, BoneBroth = { "PotOfBoneBroth", "PotForgedBoneBroth", 7 },
    Chicken = { "PotOfChickenStock", "PotForgedChickenStock", 7 } }
local bowlRecipes = {}
for _, n in ipairs({ "4", "2" }) do bowlRecipes[n] = script:match("craftRecipe MakeFishHeadStock" .. n .. "Bowls\n    {(.-)\n    }\n") end
local function checkPot(pot, minutes, bowl)
    local body = both:match("item " .. pot .. "\n    {(.-)\n    }")
    check(pot .. " starts at -10 unhappiness, -10 boredom, hunger -5 (design decision)", body
        and tonumber(body:match("UnhappyChange = (%-?%d+)")) == -10 and tonumber(body:match("BoredomChange = (%-?%d+)")) == -10
        and body:find("HungerChange = -5.0,", 1, true))
    check(pot .. " keeps 3 / 5 days and cooks " .. minutes .. " minutes", body:find("DaysFresh = 3,", 1, true) and body:find("MinutesToCook = " .. minutes .. ",", 1, true))
    for n, recipe in pairs(bowlRecipes) do
        check(pot .. " divides into " .. n .. " " .. bowl .. "s", recipe:find("Base." .. bowl .. "Clay = TraditionalPreservationFishMeat." .. pot .. ",", 1, true) ~= nil)
    end
end
for stockName, stock in pairs(STOCKS) do
    for index = 1, 2 do
        checkPot(stock[index], 70, "SoupBowl")
        for _, dish in ipairs({ "Soup", "Stew" }) do
            local forged = index == 2 and "Forged" or ""
            local potName = (index == 2 and "PotForged" or "PotOf") .. stockName .. dish
            checkPot(potName, dish == "Soup" and 50 or 70, dish .. "Bowl")
            local evolved = both:match("evolvedrecipe " .. stockName .. dish .. forged .. "\n    {(.-)\n    }")
            check(stockName .. dish .. forged .. " turns the stock into " .. potName, evolved
                and evolved:find("BaseItem = TraditionalPreservationFishMeat." .. stock[index] .. ",", 1, true)
                and evolved:find("ResultItem = TraditionalPreservationFishMeat." .. potName .. ",", 1, true)
                and evolved:find("Template = " .. dish .. ",", 1, true) and evolved:find("MaxItems = " .. stock[3] .. ",", 1, true))
            -- Vanilla offers a dish only on an uncooked base unless AddIngredientIfCooked: no stock has it, so a cooked
            -- stew takes nothing more (raw meat would stay "cooked"); the broth comes out of Take Out the Bones uncooked.
            check(stockName .. dish .. forged .. " never takes ingredients once cooked", evolved
                and evolved:find("AddIngredientIfCooked", 1, true) == nil)
        end
    end
end
for recipeName, bones in pairs({ BoilBones = "item 2 [Base.AnimalBone] mode:destroy", BoilLargeBone = "item 1 [Base.LargeAnimalBone] mode:destroy",
        BoilSmallBones = "item 6 [Base.SmallAnimalBone] mode:destroy" }) do
    local recipe = both:match("craftRecipe " .. recipeName .. "\n    {(.-)\n    }\n")
    check(recipeName .. " puts its bones in a Pot of Bones and refuses boiled ones", recipe and recipe:find(bones, 1, true)
        and recipe:find("OnTest = TraditionalPreservationFishMeat.canBoil,", 1, true) and recipe:find("-fluid 1.5 categories[Water]", 1, true)
        and recipe:find("TraditionalPreservationFishMeat.PotOfBones = Base.Pot,", 1, true))
end
local takeOut = both:match("craftRecipe TakeOutBones\n    {(.-)\n    }\n")
check("Take Out the Bones takes a cooked Pot of Bones and leaves the Pot of Bone Broth", takeOut
    and takeOut:find("flags[InheritCondition;IsCookedFoodItem]", 1, true)
    and takeOut:find("TraditionalPreservationFishMeat.PotOfBoneBroth = TraditionalPreservationFishMeat.PotOfBones,", 1, true))
local bonesPot = both:match("item PotOfBones\n    {(.-)\n    }")
check("the Pot of Bones cooks 70 minutes, isn't eaten and empties to a pot", bonesPot and bonesPot:find("MinutesToCook = 70,", 1, true)
    and bonesPot:find("CantEat = true,", 1, true) and bonesPot:find("ReplaceOnUse = Base.Pot,", 1, true))
end

for _, name in ipairs({ "SaltPressedFish", "GuttedFish", "FishHalf", "FishHead" }) do
    local body = script:match("item " .. name .. "\n    {(.-)\n    }")
    check(name .. " is dangerous uncooked", body:find("DangerousUncooked = true", 1, true) ~= nil)
end
for _, name in ipairs({ "SaltDriedFish", "ColdDriedFish", "SoakedSaltFish", "SoakedColdFish" }) do
    local body = script:match("item " .. name .. "\n    {(.-)\n    }")
    check(name .. " is safe", body:find("DangerousUncooked", 1, true) == nil)
end
check("soaking gives back most of the weight", item.values.ActualWeight > 5 and item.values.ActualWeight < 8)
check("the full process keeps most of the calories", near(item.values.Calories, 720))

local coldFish = newFood("Base.Walleye", { Calories = 800, BaseHunger = -0.6, ActualWeight = 10 })
coldFish.displayName = "Medium Walleye "
coldFish = through(coldFish, "GuttedFish")
check("gutting takes the guts and head, a fifth of the weight", near(coldFish.values.ActualWeight, 8) and coldFish.name == "Gutted Medium Walleye")
check("and the head's share of the food", near(coldFish.values.Calories, 752) and near(coldFish.values.BaseHunger, -0.564))
coldFish = through(coldFish, "ColdDriedFish")
check("cold drying leaves about a fifth of the weight", near(coldFish.values.ActualWeight, 1.76) and coldFish.name == "Walleye Stockfish (Matured)")
local soakedCold = newFood("TraditionalPreservationFishMeat.SoakedColdFish", {})
T.onCreateSoaked(newRecipeData(0, { coldFish }, { soakedCold }))
coldFish = soakedCold
check("soaking gives back about 60%", near(coldFish.values.ActualWeight, 5.28) and near(coldFish.values.Calories, 714.4))
check("and the bulk drying took", near(coldFish.values.BaseHunger, -0.564))
check("and says it was cold dried", coldFish.name == "Walleye Stockfish (Soaked)")
local spawned = newFood("TraditionalPreservationFishMeat.SaltDriedFish", { ActualWeight = 1 })
spawned.displayName = "Salt Dried Fish"
spawned = through(spawned, "SoakedSaltFish")
check("a spawned dried fish keeps the plain item name", spawned.name == nil and spawned:getModData().fishName == nil)

-- Guts
local gutsMade = {}
local inventory = { AddItem = function(_, item) table.insert(gutsMade, item) end }
function inventory:getAllTagRecurse(tag, found) return found end
ArrayList = { new = function()
    local items = {}
    local found = list(items)
    function found:add(item) table.insert(items, item) end
    return found
end }
local gutter = { getInventory = function() return inventory end }
function instanceItem(fullType) return newFood(fullType, {}) end
T.ROE_ROLL = function() return 1 end   -- no roe unless a check asks for it
local function gut(fish, stage, knife)
    gutsMade = {}
    local output = newFood("TraditionalPreservationFishMeat." .. stage, {})
    local data = newRecipeData(0, { fish }, { output })
    data.kept = { newFood(knife or "Base.KitchenKnife", {}) }
    T.onCreateGutted(data, gutter)
    return output
end
local walleye = newFood("Base.Walleye", { ActualWeight = 4, BaseHunger = -0.5, HungChange = -0.5, Calories = 400, Proteins = 80 })
walleye.displayName, walleye.age = "Medium Walleye ", 1.5
local gutted = gut(walleye, "GuttedFish")
check("gutting gives guts, then a head", #gutsMade == 2 and gutsMade[1].fullType == "Base.FishGuts" and gutsMade[2].fullType == "TraditionalPreservationFishMeat.FishHead")
check("the guts are a tenth of the fish, by weight and hunger", near(gutsMade[1].values.ActualWeight, 0.4) and near(gutsMade[1].weight, 0.4) and near(gutsMade[1].values.HungChange, -0.05))
check("and keep their own nutrition", gutsMade[1].values.Calories == nil and gutsMade[1].values.Proteins == nil)
local head = gutsMade[2]
check("the head is a tenth of the weight", near(head.values.ActualWeight, 0.4) and near(head.weight, 0.4) and head.customWeight)
check("and 6 percent of the food", near(head.values.Calories, 24) and near(head.values.Proteins, 4.8) and near(head.values.HungChange, -0.03) and near(head.values.BaseHunger, -0.03))
check("which the fish lost", near(gutted.values.Calories, 376) and near(gutted.values.Proteins, 75.2) and near(gutted.values.HungChange, -0.47))
check("the head is named for its fish, and keeps its age", head.name == "Medium Walleye Head" and head.age == 1.5)
check("the guts keep the fish's age too", gutsMade[1].age == 1.5)
check("the fish lost the guts' and head's weight", near(gutted.values.ActualWeight, 3.2))
-- A Fillet Knife: the head comes off closer (3% of the food), and roe turns up twice as often.
local filleted = gut(newFood("Base.Walleye", { ActualWeight = 4, BaseHunger = -0.5, HungChange = -0.5, Calories = 400 }),
    "GuttedFish", "Base.KnifeFillet")
check("with a Fillet Knife the head takes 3 percent and the fish keeps 97", near(gutsMade[2].values.Calories, 12)
    and near(filleted.values.Calories, 388))
local afterFillet = gut(newFood("Base.Walleye", { ActualWeight = 4, BaseHunger = -0.5, HungChange = -0.5, Calories = 400 }), "GuttedFish")
check("the next gutting with another knife is back at 6", near(gutsMade[2].values.Calories, 24) and near(afterFillet.values.Calories, 376))
check("roe as vanilla's Cut Fish: one in ten, a quarter in March and May, half in April", near(T.roeChance(0, false), 0.1)
    and near(T.roeChance(2, false), 0.25) and near(T.roeChance(4, false), 0.25) and near(T.roeChance(3, false), 0.5))
check("twice as often with a Fillet Knife, never over certain", near(T.roeChance(0, true), 0.2) and T.roeChance(3, true) == 1)
T.ROE_ROLL = function() return 0.15 end
gut(newFood("Base.Walleye", { ActualWeight = 4, BaseHunger = -0.5, HungChange = -0.5 }), "GuttedFish")
check("a roll of 0.15 in a normal month gives no roe with a kitchen knife", #gutsMade == 2)
local oldGetText = getText
getText = function(key, ...) if key == "IGUI_Fish_Big" then return "Big" end return oldGetText(key, ...) end
local bigWalleye = newFood("Base.Walleye", { ActualWeight = 4, BaseHunger = -0.5, HungChange = -0.4 })
bigWalleye.displayName = "Big Walleye "
gut(bigWalleye, "GuttedFish", "Base.KnifeFillet")
local sac = gutsMade[3]
check("but one with a Fillet Knife: a Roe Sac after the head", #gutsMade == 3 and sac.fullType == "Base.FishRoeSac")
check("a big fish's roe is a tenth of its food (what's left of it) and weight", near(sac.values.HungChange, -0.04)
    and near(sac.values.BaseHunger, -0.04) and near(sac.weight, 0.4))
getText = oldGetText
T.ROE_ROLL = function() return 1 end
gut(newFood("Base.Bluegill", { ActualWeight = 0.9 }), "GuttedFish")
check("a fish too small for a head still gives guts", #gutsMade == 1 and gutsMade[1].fullType == "Base.FishGuts")
gut(newFood("Base.Bluegill", { ActualWeight = T.HEAD_MIN_WEIGHT }), "GuttedFish")
check("the head limit is above, not at", #gutsMade == 1)
gut(newFood("Base.Bluegill", { ActualWeight = 0.6000000238418579 }), "GuttedFish")
check("a fish at 0.6 as the game keeps it gives no guts", #gutsMade == 0)
local tinyGutted = gut(newFood("Base.Bluegill", { ActualWeight = 0.5 }), "GuttedFish")
check("nor has a fish too small for vanilla to cut", #gutsMade == 0 and near(tinyGutted.values.ActualWeight, 0.5))
gut(newFood("Base.Salmon", { ActualWeight = 2 }), "GuttedFish")
check("nor has salmon, which comes cut", #gutsMade == 0)

-- Fish Head Stock
local stockHead = newFood("TraditionalPreservationFishMeat.FishHead", { Calories = 24, Proteins = 4.8, BaseHunger = -0.03, HungChange = -0.03 })
local stock = newFood("TraditionalPreservationFishMeat.PotOfFishHeadStock", { Calories = 60, BaseHunger = -0.05, HungChange = -0.05 })
function stock:addExtraItem(fullType) self.extras = self.extras or {}; table.insert(self.extras, fullType) end
local pot = newFood("Base.Pot", {})
T.onCreateHeadStock(newRecipeData(0, { pot, stockHead }, { stock }))
check("the stock carries the head's food", near(stock.values.Calories, 24) and near(stock.values.Proteins, 4.8))
check("but not its hunger: every stock reads -5", near(stock.values.BaseHunger, -0.05) and near(stock.values.HungChange, -0.05))
check("and lists the head as an ingredient", stock.extras and #stock.extras == 1 and stock.extras[1] == "TraditionalPreservationFishMeat.FishHead")

do
-- Bone Broth: Boil Bones puts two Animal Bones, one Large or six Small in a Pot of Bones; cooked, Take Out the Bones
-- gives them back boiled and leaves the broth, about 80 kcal
local function newBone(fullType)
    local bone = newFood(fullType, {})
    function bone:getHungChange() return 0 end
    function bone:getCondition() return self.condition or 5 end
    function bone:setCondition(condition) self.condition = condition end
    return bone
end
local given = {}
local cook = { getInventory = function() return { AddItem = function(_, item) table.insert(given, item) end } end }
local realInstance = instanceItem
instanceItem = function(fullType) return newBone(fullType) end
local function boil(bones)
    local pot = newFood("TraditionalPreservationFishMeat.PotOfBones", {})
    T.onCreatePotOfBones(newRecipeData(0, bones, { pot }))
    pot.age, pot.heat = 0.2, 0.9
    function pot:getHeat() return self.heat end
    return pot
end
local function takeOut(pot)
    local broth = newFood("TraditionalPreservationFishMeat.PotOfBoneBroth", { Calories = 80, BaseHunger = -0.05, HungChange = -0.05 })
    function broth:addExtraItem(fullType) self.extras = self.extras or {}; table.insert(self.extras, fullType) end
    function broth:setCooked(cooked) self.cooked = cooked end
    function broth:setBurnt(burnt) self.burnt = burnt end
    function broth:setHeat(heat) self.heat = heat end
    local data = newRecipeData(0, {}, { broth })
    function data:getAllInputItems() return list({ pot }) end
    given = {}
    T.onCreateTakeOutBones(data, cook)
    return broth
end
local bones = { newBone("Base.AnimalBone"), newBone("Base.AnimalBone") }
bones[2].condition = 3
check("a fresh bone can make stock", T.canBoil(bones[1]) and T.canBoil(newFood("Base.Pot", {})))
local pot = boil(bones)
check("Boil Bones notes the bones in the pot, with their condition", #pot:getModData()[T.BONES_KEY] == 2
    and pot:getModData()[T.BONES_KEY][2].condition == 3)
local boneBroth = takeOut(pot)
check("two bones give about 80 kcal, mostly protein", near(boneBroth.values.Calories, 80) and near(boneBroth.values.Proteins, 10) and near(boneBroth.values.Lipids, 3))
check("and no more hunger than the broth's", near(boneBroth.values.HungChange, -0.05))
check("it lists one bone icon, as Fish Head Stock lists its head", boneBroth.extras and #boneBroth.extras == 1 and boneBroth.extras[1] == "TraditionalPreservationFishMeat.BoneBrothIngredient")
check("the broth is not marked cooked (it takes ingredients), as hot and old as the pot", not boneBroth.cooked
    and boneBroth.heat == 0.9 and boneBroth.age == 0.2 and not boneBroth.burnt)
check("the broth is safe as it is: its script is not DangerousUncooked (boiled in the Pot of Bones)", (function()
    for _, pot in ipairs({ "PotOfBoneBroth", "PotForgedBoneBroth" }) do
        local body = io.open("42/media/scripts/TraditionalPreservationFishMeat_Meat.txt"):read("*a"):match("item " .. pot .. "\n    {(.-)\n    }")
        if not body or body:find("DangerousUncooked", 1, true) then return false end
    end
    return true
end)())
check("Take Out the Bones gives the bones back boiled, their condition kept", #given == 2 and given[1]:getModData().boiled
    and given[2].name == "Boiled AnimalBone" and given[2].customName and given[2].condition == 3)
check("a boiled bone makes no more stock", not T.canBoil(given[1]))
local boiledBone = given[1]

local marrow = takeOut(boil({ newBone("Base.LargeAnimalBone") }))
check("a Large bone's marrow gives more", near(marrow.values.Calories, 150) and near(marrow.values.Lipids, 12) and #given == 1)
local smalls = {}
for i = 1, 6 do smalls[i] = newBone("Base.SmallAnimalBone") end
local small = takeOut(boil(smalls))
check("six Small bones give what two Animal Bones do", near(small.values.Calories, 80) and near(small.values.Proteins, 10) and near(small.values.Lipids, 3)
    and #given == 6)
instanceItem = realInstance

-- Smashing a boiled bone gives boiled pieces
check("Smash Bone's script is left as vanilla's", loaded["SmashBone"] == nil)
local function smashData(input, pieces, recipeName)
    local craftRecipeData = newRecipeData(0, {}, pieces)
    function craftRecipeData:getAllInputItems() return list({ newFood("Base.Hammer", {}), input }) end
    function craftRecipeData:getRecipe() return { getName = function() return recipeName or "SmashBone" end } end
    return craftRecipeData
end
local pieces = { newBone("Base.SmallAnimalBone"), newBone("Base.SmallAnimalBone") }
T.onSmashBone({}, smashData(boiledBone, pieces))
check("a boiled bone smashes into boiled pieces", pieces[1]:getModData().boiled and pieces[2]:getModData().boiled and not T.canBoil(pieces[1]))
local freshPieces = { newBone("Base.SmallAnimalBone"), newBone("Base.SmallAnimalBone") }
T.onSmashBone({}, smashData(newBone("Base.AnimalBone"), freshPieces))
check("a fresh bone smashes into fresh pieces", T.canBoil(freshPieces[1]) and not freshPieces[1]:getModData().boiled)
local otherPieces = { newBone("Base.SmallAnimalBone") }
T.onSmashBone({}, smashData(boiledBone, otherPieces, "SomeOtherRecipe"))
check("another hand craft with a boiled bone marks nothing", not otherPieces[1]:getModData().boiled)

-- Chicken Stock: a foot gives its gelatin, a head a little, no hunger, and all are listed
local poultry = newFood("TraditionalPreservationFishMeat.PotOfChickenStock", { Calories = 140, BaseHunger = -0.05, HungChange = -0.05 })
function poultry:addExtraItem(fullType) self.extras = self.extras or {}; table.insert(self.extras, fullType) end
local foot = newFood("Base.ChickenFoot", { Calories = 70, Proteins = 16, Lipids = 14, Carbohydrates = 17, BaseHunger = -0.12, HungChange = -0.12 })
local hen = newFood("Base.Chicken_Hen_Brown_Head", {})
T.onCreateChickenStock(newRecipeData(0, { foot, hen }, { poultry }))
check("a foot and a head give 50 kcal", near(poultry.values.Calories, 50) and near(poultry.values.Proteins, 9) and near(poultry.values.Lipids, 1.8) and near(poultry.values.Carbohydrates, 0))
check("and no hunger: every stock reads -5", near(poultry.values.HungChange, -0.05) and near(poultry.values.BaseHunger, -0.05))
check("it lists one chicken icon, not its parts", poultry.extras and #poultry.extras == 1 and poultry.extras[1] == "TraditionalPreservationFishMeat.ChickenStockIngredient")

end

-- Ingredient stand-ins
ISAddItemInRecipe = { complete = function() return true end, checkName = function() end }
-- Vanilla's files load as nothing here; TP Core's own modules load as usual.
do
    local realRequire = require
    function require(name)
        if name:find("^TraditionalPreservationCore/") then return realRequire(name) end
    end
end
-- Every stand-in the code builds is in the scripts (checked below).
getScriptManager = function() return { FindItem = function() return true end } end
dofile("42/media/lua/shared/TraditionalPreservationFishMeatEvolved.lua")
local listed = { "TraditionalPreservationFishMeat.FishHead", "Base.Carrots", "TraditionalPreservationFishMeat.GuttedFish", "TraditionalPreservationFishMeat.SoakedColdFish" }
local extras = { size = function() return #listed end, get = function(_, i) return listed[i + 1] end, set = function(_, i, v) listed[i + 1] = v end }
T.useStandins({ getExtraItems = function() return extras end })
check("fish stages in a dish become stand-ins", listed[3] == "TraditionalPreservationFishMeat.GuttedFishIngredient" and listed[4] == "TraditionalPreservationFishMeat.SoakedColdFishIngredient")
check("everything else stays", listed[1] == "TraditionalPreservationFishMeat.FishHead" and listed[2] == "Base.Carrots")
-- A dish takes its meat's mood by the share of it used (vanilla gives a dish none of its ingredients').
do
    local function moodFood(fullType, unhappy, calories)
        local f = { fullType = fullType, unhappy = unhappy, calories = calories }
        function f:getFullType() return self.fullType end
        function f:getUnhappyChangeUnmodified() return self.unhappy end
        function f:setUnhappyChange(v) self.unhappy = v end
        function f:getCalories() return self.calories end
        return f
    end
    local wasInstanceof = instanceof
    instanceof = function() return true end
    local veal = moodFood("TraditionalPreservationFishMeat.Veal", -10, 400)
    local stew = moodFood("Base.PotOfStew", 0, 100)
    local before = T.moodBefore(veal)
    veal.calories = 100   -- vanilla took three quarters of it in
    T.carryMood(veal, stew, before)
    check("a stew takes three quarters of the Veal's cheer", near(stew.unhappy, -7.5))
    local carrot = moodFood("Base.Carrots", -5, 30)
    check("a vegetable isn't this mod's to carry", T.moodBefore(carrot) == nil)
    local plain = moodFood("Base.Steak", 0, 200)
    local plainBefore = T.moodBefore(plain)
    plain.calories = 0
    T.carryMood(plain, stew, plainBefore)
    check("a cut with no mood changes nothing", near(stew.unhappy, -7.5))
    local young = moodFood("TraditionalPreservationFishMeat.SoakedColdFish", 10, 300)
    local youngBefore = T.moodBefore(young)
    young.calories = 0
    T.carryMood(young, stew, youngBefore)
    check("a dull young stockfish, all used, dulls it by all its 10", near(stew.unhappy, 2.5))
    instanceof = wasInstanceof
end
-- Both item scripts: the meat stages are in their own file.
local bothScripts = script .. io.open("42/media/scripts/TraditionalPreservationFishMeat_Meat.txt"):read("*a")
-- In a fixed order, so the output is the same on every run.
local standinTypes = {}
for fullType in pairs(T.INGREDIENT_STANDINS) do table.insert(standinTypes, fullType) end
table.sort(standinTypes)
for _, fullType in ipairs(standinTypes) do
    local standin = T.INGREDIENT_STANDINS[fullType]
    local stage, name = fullType:match("%.(.+)$"), standin:match("%.(.+)$")
    local body = bothScripts:match("item " .. stage .. "\n    {(.-)\n    }")
    local standinBody = bothScripts:match("item " .. name .. "\n    {(.-)\n    }")
    check(name .. " exists with its stage's icon", standinBody and standinBody:find("Icon = " .. stage .. ",", 1, true) ~= nil)
    check(name .. " can't go into a dish itself", not standinBody:find("EvolvedRecipe =", 1, true))
    check(stage .. " goes into dishes", body:find("EvolvedRecipe =", 1, true) ~= nil)
end

-- Stand-ins by stage and animal (0.4.35): the dish takes the animal's food type and name, not the script's Beef.
do
local standinScript = io.open("42/media/scripts/TraditionalPreservationFishMeat_Standins.txt"):read("*a")
local itemNames = io.open("42/media/lua/shared/Translate/EN/ItemName.json"):read("*a")
local recipeNames = io.open("42/media/lua/shared/Translate/EN/EvolvedRecipeName.json"):read("*a")
check("hot smoked venison, chicken and rabbit get their own", T.standinFor("TraditionalPreservationFishMeat.HotSmokedMeat", 3)
    == "TraditionalPreservationFishMeat.HotSmokedMeatIngredient_Venison" and T.standinFor("TraditionalPreservationFishMeat.HotSmokedMeat", 10)
    == "TraditionalPreservationFishMeat.HotSmokedMeatIngredient_Chicken" and T.standinFor("TraditionalPreservationFishMeat.HotSmokedMeat", 15)
    == "TraditionalPreservationFishMeat.HotSmokedMeatIngredient_Rabbit")
check("cold smoked and dry cured beef apart, a smoked slice too", T.standinFor("TraditionalPreservationFishMeat.DryCuredMeat", 0)
    == "TraditionalPreservationFishMeat.ColdSmokedMeatIngredient_Beef" and T.standinFor("TraditionalPreservationFishMeat.DryCuredMeat", 0, true)
    == "TraditionalPreservationFishMeat.DryCuredMeatIngredient_Beef" and T.standinFor("TraditionalPreservationFishMeat.DryCuredMeatSlice", 2)
    == "TraditionalPreservationFishMeat.ColdSmokedMeatSliceIngredient_Mutton")
check("dry cured pork, a mutton slice", T.standinFor("TraditionalPreservationFishMeat.DryCuredMeat", 5, true) == "TraditionalPreservationFishMeat.DryCuredMeatIngredient_Pork"
    and T.standinFor("TraditionalPreservationFishMeat.HotSmokedMeatSlice", 2) == "TraditionalPreservationFishMeat.HotSmokedMeatSliceIngredient_Mutton")
check("no cut or another item: none", T.standinFor("TraditionalPreservationFishMeat.HotSmokedMeat", nil) == nil
    and T.standinFor("TraditionalPreservationFishMeat.SaltDriedFish", 0) == nil and T.standinFor("Base.Beef", 0) == nil)
for stage, animals in pairs({ HotSmokedMeat = { "Beef", "Mutton", "Venison", "Chicken", "Turkey", "Rabbit" },
        DryCuredMeat = { "Beef", "Mutton", "Venison", "Pork" }, SoakedCharque = { "Beef", "Mutton", "Venison" },
        HotSmokedMeatSlice = { "Beef", "Mutton", "Venison" }, DryCuredMeatSlice = { "Beef", "Mutton", "Venison", "Pork" } }) do
    for _, animal in ipairs(animals) do
        local name = stage .. "Ingredient_" .. animal
        local body = standinScript:match("item " .. name .. "\n    {(.-)\n    }")
        check(name .. " is written, named and has no dish of its own", body ~= nil and not body:find("EvolvedRecipe =", 1, true)
            and itemNames:find('"TraditionalPreservationFishMeat.' .. name .. '"', 1, true) ~= nil
            and recipeNames:find('"TraditionalPreservationFishMeat.' .. name .. '": "' .. animal .. '"', 1, true) ~= nil)
    end
end
check("venison is Venison food, mutton Meat, chicken Poultry, rabbit Game", standinScript:find("Ingredient_Venison\n    {[^}]-FoodType = Venison") ~= nil
    and standinScript:find("Ingredient_Mutton\n    {[^}]-FoodType = Meat") ~= nil and standinScript:find("Ingredient_Chicken\n    {[^}]-FoodType = Poultry") ~= nil
    and standinScript:find("Ingredient_Rabbit\n    {[^}]-FoodType = Game") ~= nil)
local dishList = { "Base.Carrots", "TraditionalPreservationFishMeat.HotSmokedMeat", "TraditionalPreservationFishMeat.HotSmokedMeat" }
local dishExtras = { size = function() return #dishList end, get = function(_, i) return dishList[i + 1] end, set = function(_, i, v) dishList[i + 1] = v end }
local dish = { getExtraItems = function() return dishExtras end }
check("the newest entry of the piece becomes its animal's", T.useAnimalStandin(dish, "TraditionalPreservationFishMeat.HotSmokedMeat",
    "TraditionalPreservationFishMeat.HotSmokedMeatIngredient_Venison") and dishList[3] == "TraditionalPreservationFishMeat.HotSmokedMeatIngredient_Venison"
    and dishList[2] == "TraditionalPreservationFishMeat.HotSmokedMeat")
check("nothing to swap without a stand-in", not T.useAnimalStandin(dish, "TraditionalPreservationFishMeat.HotSmokedMeat", nil))
end

-- Fish Head Stock names
H.texts.ContextMenu_EvolvedRecipe_FishHeadSoup = "Fish Head Soup"
H.texts.ContextMenu_EvolvedRecipe_and = "and"
H.texts.ContextMenu_EvolvedRecipe_comma = ","
local FOODS = {
    ["TraditionalPreservationFishMeat.FishHead"] = { "Fish", "Fish Head", "Fish" },
    ["TraditionalPreservationFishMeat.GuttedFishIngredient"] = { "Fish", "Gutted Fish", "Fish" },
    ["Base.Carrots"] = { "Vegetables", "Carrots" }, ["Base.Potato"] = { "Vegetables", "Potato" },
    ["Base.Rabbitmeat"] = { "Game", "Rabbit Meat" }, ["Base.Rice"] = { "Rice", "Rice" }, ["Base.Mushroom"] = { "Mushroom", "Mushroom" },
    ["Base.Pepper"] = { "NoExplicit", "Pepper" }, ["Base.Salt"] = { "NoExplicit", "Salt" },
}
for _, foodType in ipairs({ "Vegetables", "Game", "Rice", "Mushroom", "Fish" }) do H.texts["ContextMenu_FoodType_" .. foodType] = foodType end
function isItemFood(fullType) return FOODS[fullType] ~= nil end
function hasItemTag(fullType) return fullType == "Base.Salt" end
ItemTag.MINOR_INGREDIENT = "minor"
function getItemFoodType(fullType) return FOODS[fullType][1] end
function getItemDisplayName(fullType) return FOODS[fullType][2] end
function getItemEvolvedRecipeName(fullType) return FOODS[fullType][3] end
local function javaList(items) return { size = function() return #items end, get = function(_, i) return items[i + 1] end } end
local recipe = { getUntranslatedName = function() return "FishHeadSoup" end }
local function stockNamed(extras, spices)
    return T.stockName({ getExtraItems = function() return javaList(extras) end, getSpices = function() return spices and javaList(spices) end }, recipe)
end
check("the head alone leaves the name be", stockNamed({ "TraditionalPreservationFishMeat.FishHead" }) == nil)
check("a fish is named after the soup", stockNamed({ "TraditionalPreservationFishMeat.FishHead", "TraditionalPreservationFishMeat.GuttedFishIngredient" }) == "Fish Head Soup with Fish")
check("two kinds join with and", stockNamed({ "TraditionalPreservationFishMeat.FishHead", "TraditionalPreservationFishMeat.GuttedFishIngredient", "Base.Carrots" }) == "Fish Head Soup with Fish and Carrots")
check("two vegetables become Vegetables", stockNamed({ "TraditionalPreservationFishMeat.FishHead", "Base.Carrots", "Base.Potato" }) == "Fish Head Soup with Vegetables")
check("three kinds use a comma", stockNamed({ "TraditionalPreservationFishMeat.FishHead", "Base.Carrots", "Base.Rabbitmeat", "Base.Rice" }) == "Fish Head Soup with Carrots, Rabbit Meat and Rice")
check("more than three is just the soup", stockNamed({ "TraditionalPreservationFishMeat.FishHead", "Base.Carrots", "Base.Rabbitmeat", "Base.Rice", "Base.Mushroom" }) == "Fish Head Soup")
check("a seasoning is named while there's room", stockNamed({ "TraditionalPreservationFishMeat.FishHead", "Base.Carrots" }, { "Base.Pepper" }) == "Fish Head Soup with Carrots and Pepper")
check("minor seasonings such as salt aren't", stockNamed({ "TraditionalPreservationFishMeat.FishHead", "Base.Carrots" }, { "Base.Salt" }) == "Fish Head Soup with Carrots")
check("seasonings drop out past three", stockNamed({ "TraditionalPreservationFishMeat.FishHead", "Base.Carrots", "Base.Rabbitmeat", "Base.Rice" }, { "Base.Pepper" }) == "Fish Head Soup with Carrots, Rabbit Meat and Rice")
do
H.texts.ContextMenu_EvolvedRecipe_ChickenStew = "Chicken Stew"
FOODS["Base.ChickenFoot"] = { "NoExplicit", "Chicken Foot" }
FOODS["Base.Turkey_Hen_Head"] = { "NoExplicit", "Turkey Head" }
local poultryRecipe = { getUntranslatedName = function() return "ChickenStew" end }
local function poultryNamed(extras)
    return T.stockName({ getExtraItems = function() return javaList(extras) end, getSpices = function() return nil end }, poultryRecipe)
end
FOODS["TraditionalPreservationFishMeat.ChickenStockIngredient"] = { "NoExplicit", "Chicken Stock" }
check("a Chicken Stew's stock icon leaves the name be", poultryNamed({ "TraditionalPreservationFishMeat.ChickenStockIngredient" }) == nil)
check("and isn't named with what went in", poultryNamed({ "TraditionalPreservationFishMeat.ChickenStockIngredient", "Base.Carrots" }) == "Chicken Stew with Carrots")
check("nor are an older pot's feet and heads", poultryNamed({ "Base.ChickenFoot", "Base.Turkey_Hen_Head", "Base.Carrots" }) == "Chicken Stew with Carrots")

-- Stock bowls are named after the stock, not the pot
H.texts.Tooltip_food_Bowl = "Bowl of %1"
H.texts.ContextMenu_EvolvedRecipe_BoneBroth = "Bone Broth"
local function bowlsFrom(potName)
    local pot = newFood("TraditionalPreservationFishMeat.PotOfBoneBroth", {})
    function pot:getDisplayName() return potName end
    local bowls = { newFood("Base.StewBowl", {}), newFood("Base.StewBowl", {}), newFood("Base.Pot", {}) }
    T.onCreateStockBowls(newRecipeData(0, { newFood("Base.Bowl", {}), pot }, bowls))
    return bowls
end
local savedName = getItemNameFromFullType
function getItemNameFromFullType(fullType)
    if fullType == "TraditionalPreservationFishMeat.PotOfBoneBroth" then return "Pot of Bone Broth" end
    return savedName(fullType)
end
local plain = bowlsFrom("Pot of Bone Broth")
check("a plain stock's bowls are Bowl of Bone Broth", plain[1].name == "Bowl of Bone Broth" and plain[2].name == "Bowl of Bone Broth" and plain[1].customName)
check("the pot keeps its name", plain[3].name == nil)
check("a named stock's bowls keep its name", bowlsFrom("Bone Broth with Carrots")[1].name == "Bowl of Bone Broth with Carrots")
getItemNameFromFullType = savedName
end
check("a second head added as an ingredient is named", stockNamed({ "TraditionalPreservationFishMeat.FishHead", "TraditionalPreservationFishMeat.FishHead" }) == "Fish Head Soup with Fish")

-- The stock's first soup or stew: vanilla makes a fresh pot, with no mood and no listed parts; they come back
do
local function moodItem(fullType, unhappy, boredom, extras)
    local item = { fullType = fullType, unhappy = unhappy, boredom = boredom, list = extras }
    function item:getFullType() return self.fullType end
    function item:getUnhappyChangeUnmodified() return self.unhappy end
    function item:getBoredomChangeUnmodified() return self.boredom end
    function item:setUnhappyChange(x) self.unhappy = x end
    function item:setBoredomChange(x) self.boredom = x end
    function item:isCustomName() return false end
    function item:setName(x) self.name = x end
    function item:getSpices() return nil end
    function item:getExtraItems()
        local list = self.list
        return { size = function() return #list end, get = function(_, i) return list[i + 1] end,
            clear = function() for i = #list, 1, -1 do list[i] = nil end end }
    end
    function item:addExtraItem(x) table.insert(self.list, x) end
    return item
end
function isServer() return true end
local stockPot = moodItem("TraditionalPreservationFishMeat.PotOfFishHeadStock", -10, -10, { "TraditionalPreservationFishMeat.FishHead" })
local soup = moodItem("TraditionalPreservationFishMeat.PotOfFishHeadSoup", -2, 0, { "Base.Carrots" })
T.carryStock(stockPot, soup, recipe)
check("the soup gets the stock's -10 unhappiness and -10 boredom, on top of what went in", soup.unhappy == -12 and soup.boredom == -10)
check("and its head, listed first", #soup.list == 2 and soup.list[1] == "TraditionalPreservationFishMeat.FishHead" and soup.list[2] == "Base.Carrots")
check("and is named with the head skipped", soup.name == "Fish Head Soup with Carrots")
local again = moodItem("TraditionalPreservationFishMeat.PotOfFishHeadSoup", -12, -10, { "Base.Carrots" })
T.carryStock(again, again, recipe)
check("a soup taking more keeps its mood as it is", again.unhappy == -12 and again.boredom == -10 and #again.list == 1)
local plain = moodItem("Base.WaterPot", 0, 0, {})
local vanillaSoup = moodItem("Base.PotOfSoupRecipe", 0, 0, { "Base.Carrots" })
T.carryStock(plain, vanillaSoup, recipe)
check("a vanilla soup is left alone", vanillaSoup.unhappy == 0 and vanillaSoup.name == nil)
end

-- What the tub takes (0.4.66): raw fish whole up to MIN_SLICE_WEIGHT, gutted, halved or filleted; a bigger whole fish
-- is gutted first, one over SALT_WHOLE_MAX split; meat as vanilla cuts it.
do
instanceof = function(item, name) return name == "Food" and item.fullType ~= "Base.HuntingKnife" end
local function refusal(fullType, weight) return T.tubItemRefusal(newFood(fullType, { ActualWeight = weight })) end
check("a small fish goes in whole, guts and all", refusal("Base.Bluegill", 0.5) == nil and refusal("Base.Bluegill", T.MIN_SLICE_WEIGHT) == nil)
-- The game keeps 0.6 as the float 0.6000000238 (0.4.67: it was refused).
check("a fish at 0.6 as the game keeps it goes in whole", refusal("Base.Bluegill", 0.6000000238418579) == nil)
check("a bigger whole fish is gutted first", refusal("Base.Walleye", 0.7) == "GutFirst" and refusal("Base.Walleye", 4.6) == "GutFirst")
check("a fillet, salmon and a gutted fish go in", refusal("Base.FishFillet", 4) == nil and refusal("Base.Salmon", 2) == nil
    and refusal(T.GUTTED_FISH, 4.5) == nil)
check("a gutted fish over 4.5 weight is split first; a half of any size goes in", refusal(T.GUTTED_FISH, 9) == "SplitFirst"
    and refusal(T.FISH_HALF, 9) == nil)
check("meat goes in as vanilla cuts it", refusal("Base.Beef", 5) == nil and refusal(T.LEG_OF_PORK, 2.5) == nil)
check("anything else is not for the tub", refusal("Base.HuntingKnife", 1) == "NotForTub" and refusal(T.PRESSED_FISH, 1) == "NotForTub")
local rotten = newFood("Base.Bluegill", { ActualWeight = 0.5 })
function rotten:isRotten() return true end
check("nor a rotten, frozen or cooked piece", T.tubItemRefusal(rotten) == "Spoilt")
local tub = {}
T.putInTub(tub, T.tubPiece(newFood("Base.Bluegill", { ActualWeight = 0.5 }), 0))
check("the first piece decides fish or meat", T.tubRefusal(tub, "meat", 0.5) == "Mixed" and T.tubRefusal(tub, "fish", 0.5) == nil)
check("weight counts against the 50", T.tubRefusal(tub, "fish", T.TUB_CAPACITY) == "Full")
for _ = 2, T.TUB_MAX_ITEMS do T.putInTub(tub, T.tubPiece(newFood("Base.Bluegill", { ActualWeight = 0.1 }), 0)) end
check("and pieces against the 35", T.tubRefusal(tub, "fish", 0.1) == "Full")
check("the fish row starts it, the meat rows don't", T.startRefusal(tub, "fish", { salt = 100, board = true, stone = true }) == nil
    and T.startRefusal(tub, "corn", { salt = 100, board = true, stone = true }) == "WrongKind")
check("it wants its salt, a plank and a stone", T.startRefusal(tub, "fish", { salt = T.tubSalt(tub) - 1, board = true, stone = true }) == "NoSalt"
    and T.startRefusal(tub, "fish", { salt = 100, stone = true }) == "NoBoard" and T.startRefusal(tub, "fish", { salt = 100, board = true }) == "NoStone")
check("an empty tub starts nothing", T.startRefusal({}, "fish", { salt = 100, board = true, stone = true }) == "Empty")
local back = T.unpackTub(tub, 48)
check("Unpack gives everything back, a day older for each day in", #back == T.TUB_MAX_ITEMS and back[1].age == 2 and T.tubStage(tub) == "Empty")
instanceof = nil
end

-- Salt by the packed fish's weight (C11)
local cutFillet = newFood("Base.FishFillet", { ActualWeight = 0.5 })
cutFillet.customWeight = true
check("a half-weight fish too small to gut takes two quarter steps, 4", T.saltFor(newFood("Base.Bluegill", { ActualWeight = 0.5 })) == 4)
check("a small panfish takes one step, 2, and never less", T.saltFor(newFood("Base.Bluegill", { ActualWeight = 0.3 })) == 2
    and T.saltFor(newFood("Base.Bluegill", { ActualWeight = 0.05 })) == 2)
check("a whole fish pays for what is left once gutted", T.saltFor(newFood("Base.Walleye", { ActualWeight = 4 })) == 28)
check("a whole number of steps pays no extra", T.saltFor(newFood("TraditionalPreservationFishMeat.GuttedFish", { ActualWeight = 1 })) == 8)
check("a gutted fish or a half by its weight, to the nearest step", T.saltFor(gutted) == 26)
check("a fillet vanilla cut pays for its food, half the gutted fish", T.saltFor(cutFillet) == 36)
check("a loot fillet, by its own weight", T.saltFor(newFood("Base.FishFillet", { ActualWeight = 0.2 })) == 2)
check("about 15% of the fish's weight, a use weighing 0.02", near(T.SALT_PER_STEP / T.SALT_STEP * 0.02, 0.16))
check("and counts in the tub that heavy (C26)", near(T.tubPiece(cutFillet, 0).tubWeight, 4.5) and T.tubPiece(cutFillet, 0).salt == 36)

local function saltItem(fullType, uses)
    local item = newFood(fullType, {})
    item.salt, item.uses = true, uses
    function item:getCurrentUses() return self.uses end
    function item:setCurrentUses(currentUses) self.uses = currentUses end
    function item:getWorldItem() return nil end
    return item
end
instanceof = function(item, name) return name == "Food" and item.fullType ~= "Base.HuntingKnife" end
local carried = {}
local salter = { getInventory = function() return {
    getAllTagRecurse = function(_, tag, found)
        for _, item in ipairs(carried) do if item:hasTag(tag) then found:add(item) end end
        return found
    end,
    AddItem = function() end,
} end }
local removed = {}
local container = { Remove = function(_, item) table.insert(removed, item) end }
local function carry(...)
    carried, removed = { ... }, {}
    for _, item in ipairs(carried) do function item:getContainer() return container end end
end
local walleye4 = newFood(T.GUTTED_FISH, { ActualWeight = 4.05 })  -- 16 quarter steps, 32 salt
local fourTub = {}
T.putInTub(fourTub, T.tubPiece(walleye4, 0))
T.putInTub(fourTub, T.tubPiece(newFood("Base.Bluegill", { ActualWeight = 0.5 }), 0))
check("a batch takes each piece's salt", T.tubSalt(fourTub) == 36)
check("31 salt carried can't start it, 36 can", T.startRefusal(fourTub, "fish", { salt = 35, board = true, stone = true }) == "NoSalt"
    and T.startRefusal(fourTub, "fish", { salt = 36, board = true, stone = true }) == nil)
instanceof = nil

-- How a piece looks on the rack
local function rolled(fullType)
    local seen = {}
    for roll = 0, 11 do
        nextRoll = roll
        local _, piece = hang(newFood(fullType, { ActualWeight = 1 }))
        seen[piece.state.style] = true
    end
    return seen
end
local saltLooks = rolled(T.PRESSED_FISH)
check("salt fish can be whole, gutted or half", saltLooks[T.STYLE_SALT] and saltLooks[T.STYLE_SALT_GUTTED] and saltLooks[T.STYLE_SALT_HALF])
check("in salt colours only", not saltLooks[T.STYLE_GUTTED] and not saltLooks[T.STYLE_HALF])
local coldLooks = rolled(T.GUTTED_FISH)
check("cold fish are gutted or half, never whole", coldLooks[T.STYLE_GUTTED] and coldLooks[T.STYLE_HALF] and not coldLooks[T.STYLE_SALT])
nextRoll = 2
local _, styled = hang(newFood(T.GUTTED_FISH, { ActualWeight = 1 }))
styled.doneHour = hours
check("a finished piece keeps the look it had", T.rackOutput(styled, hours):getModData().style == T.STYLE_HALF)

-- Splitting
local heavy = through(newFood("Base.Walleye", { Calories = 800, BaseHunger = -0.6, HungChange = -0.6, ActualWeight = 4 }), "GuttedFish")
heavy.displayName = nil
check("a fish that fits a stack can't be split", not T.canSplit(through(newFood("Base.Walleye", { ActualWeight = 2 }), "GuttedFish")))
check("a heavier one can", T.canSplit(heavy) and T.canSplit(newFood("Base.KitchenKnife", {})))
local halfOne, halfTwo = newFood("TraditionalPreservationFishMeat.FishHalf", {}), newFood("TraditionalPreservationFishMeat.FishHalf", {})
T.onCreateSplit(newRecipeData(0, { heavy }, { halfOne, halfTwo }))
check("each half keeps half of everything", near(halfOne.values.ActualWeight, 1.6) and near(halfTwo.values.Calories, 376) and near(halfOne.values.HungChange, -0.282))
check("a half is named for its fish, without Gutted", halfOne.name == "Fish Half")
check("a half can't be sliced", not T.canSlice(halfOne))
local driedHalf = through(halfOne, "ColdDriedFish")
check("a cold dried half is stockfish of its species", driedHalf.name == "Walleye Stockfish (Matured)")
local saltedHalf = through(through(halfTwo, "SaltPressedFish"), "SaltDriedFish")
check("a half can take the salt route too", saltedHalf.name == "Fish Half (Salt Dried)" and not T.canSlice(saltedHalf))
check("and stays a half in its icon", saltedHalf.modelIndex == halfTwo.modelIndex + #T.FISH_ICONS * 2)
check("as it does when cold dried", driedHalf.modelIndex == halfOne.modelIndex + #T.FISH_ICONS * 2)
local saltedGutted = through(heavy, "SaltPressedFish")
check("a gutted fish stays headless through the salt route", saltedGutted.modelIndex == heavy.modelIndex + #T.FISH_ICONS)
-- Splitting a gutted fish at a later stage (user, session 53): halves of that stage.
check("a gutted Salt Cured fish too heavy for a frame can be split", saltedGutted.values.ActualWeight > 2.5 and T.canSplit(saltedGutted))
check("one that fits a frame can't", not T.canSplit(through(through(newFood("Base.Walleye", { ActualWeight = 2 }), "GuttedFish"), "SaltPressedFish")))
check("nor a small fish salted whole, with its guts", not T.canSplit(through(newFood("Base.Bluegill", { ActualWeight = 3 }), "SaltPressedFish")))
check("nor a salt half", not T.canSplit(through(halfTwo, "SaltPressedFish")))
saltedGutted:getModData().rinsed = true
local saltOne, saltTwo = newFood("TraditionalPreservationFishMeat.SaltPressedFish", {}), newFood("TraditionalPreservationFishMeat.SaltPressedFish", {})
T.onCreateSplit(newRecipeData(0, { saltedGutted }, { saltOne, saltTwo }))
check("Salt Cured halves: half the food and weight, a half's icon, the stage's markers kept",
    near(saltOne.values.ActualWeight, saltedGutted.values.ActualWeight / 2) and near(saltTwo.values.Calories, saltedGutted.values.Calories / 2)
    and saltOne.modelIndex == saltedGutted.modelIndex + #T.FISH_ICONS and saltOne:getModData().rinsed == true
    and saltOne:getModData().sliceable == false)
check("named as a half at its stage", saltOne.name:find("Half", 1, true) ~= nil and saltOne.name:find("Salt Cured", 1, true) ~= nil
    and saltOne.name:find("Gutted", 1, true) == nil)
check("and hang on a frame", saltOne.values.ActualWeight <= 2.5)
local stockfish = through(heavy, "ColdDriedFish")
stockfish:getModData().matureAge = 5
check("a stockfish over the slicing weight can be split, any size worth halving", stockfish.values.ActualWeight > T.MIN_SLICE_WEIGHT
    and T.canSplit(stockfish))
local coldOne, coldTwo = newFood("TraditionalPreservationFishMeat.ColdDriedFish", {}), newFood("TraditionalPreservationFishMeat.ColdDriedFish", {})
T.onCreateSplit(newRecipeData(0, { stockfish }, { coldOne, coldTwo }))
check("stockfish halves keep their maturing", coldOne:getModData().matureAge == 5 and coldOne.modelIndex == stockfish.modelIndex + #T.FISH_ICONS)
check("a Salt Dried gutted fish can be split", T.canSplit(through(saltedGutted, "SaltDriedFish")))
heavy:getModData().fishName = "Big Walleye"
check("and keeps Gutted in its name", through(heavy, "SaltPressedFish").name == "Gutted Big Walleye (Salt Cured)")


-- What a rack gives for input once it is done, made as output (the script's item, standing in for instanceItem).
local function driedFrom(input, output)
    local instance = instanceItem
    instanceItem = function() return output end
    local _, piece = hang(input)
    piece.doneHour = hours
    local item = T.rackOutput(piece, hours)
    instanceItem = instance
    return item
end

-- Maturing
local function coldDried(age)
    local gutted = through(newFood("Base.Walleye", { ActualWeight = 3 }), "GuttedFish")
    local dried = driedFrom(gutted, newFood("TraditionalPreservationFishMeat.ColdDriedFish", {}))
    dried.age = age
    T.rename(dried)
    return dried
end
local fresh = coldDried(0)
check("stockfish comes off the frame with no age word", T.ripeness(fresh) == 0 and fresh.name == "Walleye Stockfish")
check("its tooltip says how far along it is", fresh.tooltip == "Tooltip_TraditionalPreservationFishMeat_ColdDried_0")
local halfway = coldDried(T.MATURE_DAYS / 2 + 1)
check("it ripens on its food clock", near(T.ripeness(halfway), 0.5 + 1 / T.MATURE_DAYS) and halfway.tooltip == "Tooltip_TraditionalPreservationFishMeat_ColdDried_50")
local ripe = coldDried(T.MATURE_DAYS + 30)
check("after MATURE_DAYS it is ripe", T.ripeness(ripe) == 1 and ripe.name == "Walleye Stockfish (Matured)")
check("and the tooltip goes back to the plain one", ripe.tooltip == "Tooltip_TraditionalPreservationFishMeat_ColdDried")
local stale = newFood("TraditionalPreservationFishMeat.ColdDriedFish", {})
stale.age = 3
stale:getModData().fishName = "Small Bass"
stale.name = "Cold Dried Small Bass"
T.rename(stale)
check("stockfish spawned with no stamp counts as ripe, under its name", T.ripeness(stale) == 1 and stale.name == "Small Bass Stockfish (Matured)")
local function soak(dried)
    local soaked = newFood("TraditionalPreservationFishMeat.SoakedColdFish", {})
    T.onCreateSoaked(newRecipeData(0, { dried }, { soaked }))
    return soaked
end
local soakedFresh, soakedHalf, soakedRipe = soak(fresh), soak(coldDried(T.MATURE_DAYS / 2)), soak(ripe)
check("unripe stockfish soaks into a dull fish", soakedFresh.unhappy == T.MATURE_UNHAPPY and soakedFresh.name == "Walleye Stockfish (Soaked)")
check("halfway is neither", soakedHalf.unhappy == 0)
check("ripe stockfish cheers you up", soakedRipe.unhappy == -T.MATURE_UNHAPPY and soakedRipe.name == "Walleye Stockfish (Soaked)")
check("the soaked fish keeps how ripe it was", T.ripeness(soakedHalf) == 0.5)
-- Soaking gives back water, not age: fresh in, a whole fresh soaked fish out; stale in, stale out (vanilla's share).
local nearlyOld = coldDried(T.MATURE_DAYS)
nearlyOld.age, nearlyOld.offAge = 354, 365
local soakedNearly = newFood("TraditionalPreservationFishMeat.SoakedColdFish", {})
soakedNearly.age, soakedNearly.offAge = 2 * 354 / 365, 2
T.onCreateSoaked(newRecipeData(0, { nearlyOld }, { soakedNearly }))
check("stockfish 11 days from stale soaks into a fish with its whole 2 days", soakedNearly.age == 0)
local saltDried = newFood("TraditionalPreservationFishMeat.SaltDriedFish", {})
saltDried.age, saltDried.offAge = 109, 120
local soakedSalt = newFood("TraditionalPreservationFishMeat.SoakedSaltFish", {})
soakedSalt.age, soakedSalt.offAge = 2 * 109 / 120, 2
T.onCreateSoak(newRecipeData(0, { saltDried }, { soakedSalt }))
check("salt dried fish 11 days from stale soaks fresh, not 4 hours from stale", soakedSalt.age == 0)
local staleSalt = newFood("TraditionalPreservationFishMeat.SaltDriedFish", {})
staleSalt.age, staleSalt.offAge = 130, 120
local soakedStale = newFood("TraditionalPreservationFishMeat.SoakedSaltFish", {})
soakedStale.age, soakedStale.offAge = 2 * 130 / 120, 2
T.onCreateSoak(newRecipeData(0, { staleSalt }, { soakedStale }))
check("a stale salt fish soaks into a stale one", soakedStale.age == 2 * 130 / 120)

-- Soak at Sink makes what the recipe makes: the age as InheritFoodAge carries it (Food.copyAgeFrom), then the OnCreate.
do
    local realInstance = instanceItem
    instanceItem = function(fullType)
        local made = newFood(fullType, {})
        made.offAge = 2
        function made:copyAgeFrom(other) self.age = self.offAge * other.age / other.offAge end
        return made
    end
    check("each dried kind soaks into its soaked kind", T.SOAKS[T.SALT_DRIED] == T.SOAKED_SALT_FISH
        and T.SOAKS[T.COLD_DRIED] == T.SOAKED_COLD_FISH and T.SOAKS[T.CHARQUE] == T.SOAKED_CHARQUE)
    local freshDried = newFood("TraditionalPreservationFishMeat.SaltDriedFish", {})
    freshDried.age, freshDried.offAge = 109, 120
    local atSink = T.soakFrom(freshDried)
    check("at a sink a salt dried fish soaks into Soaked fish with its whole fresh days", atSink:getFullType() == T.SOAKED_SALT_FISH and atSink.age == 0)
    local staleDried = newFood("TraditionalPreservationFishMeat.SaltDriedFish", {})
    staleDried.age, staleDried.offAge = 130, 120
    check("and a stale one stale, as the recipe", T.soakFrom(staleDried).age == 2 * 130 / 120)
    local stock = newFood("TraditionalPreservationFishMeat.ColdDriedFish", {})
    stock.age, stock.offAge = 10, 365
    local soakedStock = T.soakFrom(stock)
    check("a stockfish soaks with its ripeness fixed", soakedStock:getFullType() == T.SOAKED_COLD_FISH and soakedStock:getModData().ripeness ~= nil)
    instanceItem = realInstance
end
local ripeFillet = slice(ripe, "ColdDriedFish")
ripeFillet.age = ripe.age
check("a slice of stockfish keeps its ripeness", T.ripeness(ripeFillet) == 1)
local oldSoaked = newFood("TraditionalPreservationFishMeat.SoakedColdFish", {})
oldSoaked:getModData().fishName = "Small Bass"
T.rename(oldSoaked)
check("a fish soaked before maturing is Soaked stockfish", oldSoaked.name == "Small Bass Stockfish (Soaked)")
local tooltips = io.open("42/media/lua/shared/Translate/EN/Tooltip.json"):read("*a")
for tenth = 0, 90, 10 do
    check("the tooltip has a text for " .. tenth .. "%", tooltips:find('"Tooltip_TraditionalPreservationFishMeat_ColdDried_' .. tenth .. '"', 1, true) ~= nil)
end
local script = io.open("42/media/scripts/TraditionalPreservationFishMeat.txt"):read("*a")
check("soaking stockfish goes through onCreateSoaked", script:match("craftRecipe SoakColdFish.-OnCreate = ([%w%.]+)") == "TraditionalPreservationFishMeat.onCreateSoaked")
check("soaking salt fish goes through onCreateSoak", script:match("craftRecipe SoakSaltFish.-OnCreate = ([%w%.]+)") == "TraditionalPreservationFishMeat.onCreateSoak")
check("soaking charque goes through onCreateSoak", io.open("42/media/scripts/TraditionalPreservationFishMeat_Meat.txt"):read("*a"):match("craftRecipe SoakCharque.-OnCreate = ([%w%.]+)") == "TraditionalPreservationFishMeat.onCreateSoak")
-- A mapper line reads output = input (vanilla's Base.IronBarHalf = Base.IronBar): a raw gutted fish splits into halves.
local halfStage = script:match("itemMapper halfStage%s*{(.-)}")
check("Split Fish's mapper gives a Fish Half for a Gutted Fish (output on the left)", halfStage
    and halfStage:find("TraditionalPreservationFishMeat.FishHalf = TraditionalPreservationFishMeat.GuttedFish", 1, true) ~= nil)

-- Rinsing
local unrinsed = through(through(packedBass, "SaltPressedFish"), "SaltDriedFish")
unrinsed.thirst = 0.3
local toRinse = through(packedBass, "SaltPressedFish")
toRinse.thirst = 0.2
check("a Salt Cured fish can be rinsed", T.canRinse(toRinse))
check("other stages can't", not T.canRinse(packedBass) and not T.canRinse(unrinsed) and not T.canRinse(fresh))
check("rinsing works once", T.rinse(toRinse) and not T.canRinse(toRinse) and not T.rinse(toRinse))
check("a rinsed pressed fish is less salty and keeps a tenth less", near(toRinse.thirst, 0.2 * T.RINSED_THIRST) and toRinse.offAge == 108 and toRinse.offAgeMax == 162)
check("and says so", toRinse.name == "Medium Walleye (Salt Cured, Rinsed)")
local rinsedDried = newFood("TraditionalPreservationFishMeat.SaltDriedFish", {})
rinsedDried.thirst = 0.3
rinsedDried.unhappy = 3
driedFrom(toRinse, rinsedDried)
check("the dried fish from it keeps the rinse: thirst 30 to 20, no sharp tang", near(rinsedDried.thirst, 0.2) and rinsedDried.unhappy == 0)
check("and keeps a tenth less long, counted from its own script", rinsedDried.offAge == 108)
check("and its name says so", rinsedDried.name == "Medium Walleye (Salt Dried, Rinsed)")
check("an unrinsed fish is as it was", unrinsed.thirst == 0.3 and unrinsed.offAge == nil and unrinsed.name == "Medium Walleye (Salt Dried)")
local rinsedFillet = slice(rinsedDried, "SaltDriedFish")
check("a slice of rinsed fish is rinsed too", rinsedFillet:getModData().rinsed and rinsedFillet.offAge == 108)
local soakedRinsed = through(rinsedDried, "SoakedSaltFish")
check("soaking doesn't rinse a second time", soakedRinsed.offAge == nil and soakedRinsed.name == "Medium Walleye (Soaked, Salt Dried)")

-- The Rinse recipe
local beforeRecipe = through(packedBass, "SaltPressedFish")
beforeRecipe.thirst, beforeRecipe.age = 0.2, 4
beforeRecipe:getModData().stackId = 7
check("the recipe's test lets the water container through", T.canRinseInput(newFood("Base.WaterBottle", {})))
check("and a fish not rinsed yet", T.canRinseInput(beforeRecipe))
local fromRecipe = newFood("TraditionalPreservationFishMeat.SaltPressedFish", {})
fromRecipe.thirst = 0.2
T.onCreateRinsed(newRecipeData(0, { beforeRecipe }, { fromRecipe }))
check("the rinsed fish is the same fish: food, weight, age, data", fromRecipe.values.Calories == beforeRecipe.values.Calories
    and fromRecipe.values.ActualWeight == beforeRecipe.values.ActualWeight and fromRecipe.age == 4
    and fromRecipe:getModData().stackId == 7 and fromRecipe:getModData().fishName == beforeRecipe:getModData().fishName)
check("only rinsed", fromRecipe:getModData().rinsed and near(fromRecipe.thirst, 0.2 * T.RINSED_THIRST) and fromRecipe.offAge == 108)
check("named so", fromRecipe.name == "Medium Walleye (Salt Cured, Rinsed)")
check("and the test turns it down a second time", not T.canRinseInput(fromRecipe))
local rinseRecipe = script:match("craftRecipe RinseSaltedFish(.-)\n    }\n")
check("the recipe takes 0.15 L of clean water", rinseRecipe:find("-fluid " .. T.RINSE_LITRES .. " [Water]", 1, true) ~= nil)
check("and goes through canRinseInput and onCreateRinsed", rinseRecipe:find("OnTest = TraditionalPreservationFishMeat.canRinseInput", 1, true)
    and rinseRecipe:find("OnCreate = TraditionalPreservationFishMeat.onCreateRinsed", 1, true))

-- Charque, phase 3b: red meat in the Salting Tub (a function of its own: the main chunk is at Lua's 200 locals)
;(function()
    check("a 0.5 cut presses for two days", T.meatPressHours(0.5) == 48)
    check("a 0.3 cut, by weight", near(T.meatPressHours(0.3), 28.8))
    check("never under a day, never over two", T.meatPressHours(0.1) == T.PRESS_MIN_HOURS and T.meatPressHours(2) == T.PRESS_HOURS)
    local steaks = packedTub("Base.Steak", { 0.3, 0.3 })
    check("a batch of steaks sets its own hours", near(T.tubHours(steaks, "corn"), 28.8))
    local mixedCuts = packedTub("Base.Beef", { 0.3, 0.5, 0.3 })
    check("the heaviest cut sets the batch", T.tubHours(mixedCuts, "corn") == 48)
    check("a frame takes cured meat", T.fishRefusal(T.CURED_MEAT) == nil)

    local steak = newFood("Base.Steak", { Calories = 220, Proteins = 31.62, Lipids = 9.35, BaseHunger = -0.4, HungChange = -0.4, ActualWeight = 0.3 })
    steak.displayName = "Steak "
    check("a steak counts in the tub as all of it", near(T.tubPiece(steak, 0).tubWeight, 0.3))
    check("and has no guts or head", not T.hasGuts(steak) and not T.hasHead(steak))
    local curedSteak = through(steak, "SaltCuredMeat")
    check("curing takes 7 to 12 percent", near(curedSteak.values.ActualWeight, 0.3 * keptShare))
    check("the cured cut keeps its food, icon and name", curedSteak.values.Calories == 220 and curedSteak.modelIndex == 1
        and curedSteak.name == "Steak (Corned)")
    check("a cut has nothing to slice", not T.canSlice(curedSteak))
    local venison = newFood("Base.Venison", { ActualWeight = 0.5 })
    check("venison is the fourth icon", through(venison, "SaltCuredMeat").modelIndex == 3)
    check("a Beef takes 4 salt, as a half-weight fish, and a Steak 2", T.saltFor(newFood("Base.Beef", { ActualWeight = 0.5 })) == 4
        and T.saltFor(steak) == 2)
    instanceof = function(_, name) return name == "Food" end
    check("a cut is never too big to salt whole", T.tubItemRefusal(newFood("Base.Beef", { ActualWeight = 5 })) == nil)
    instanceof = nil

    -- Pork and the leg (6a)
    local rawPork = newFood("Base.Pork", { ActualWeight = 0.5 })
    local pork = through(rawPork, "SaltCuredMeat")
    local leg = newFood(T.LEG_OF_PORK, { ActualWeight = 2.5 })
    local curedLeg = through(leg, "SaltCuredMeat")
    check("pork and the leg take their own icons", pork.modelIndex == 4 and curedLeg.modelIndex == T.LEG_INDEX)
    check("a leg takes half fish's salt, 10 for 2.5", T.saltFor(leg) == 10 and T.saltFor(rawPork) == 4)
    check("pork is pork, beef is not", T.isPork(pork) and T.isPork(curedLeg) and not T.isPork(curedSteak))
    check("the tub knows pork and a leg as they go in", T.tubPiece(rawPork, 0).pork and T.tubPiece(leg, 0).leg and not T.tubPiece(steak, 0).pork)
    -- Poultry and rabbit (0.4.34): their own icons, a brine's salt, Corned for 3 / 6 days
    local wholeChicken = newFood("Base.ChickenWhole", { ActualWeight = 1.2 })
    local rabbit = newFood("Base.Rabbitmeat", { ActualWeight = 0.3 })
    check("poultry takes a brine's salt, half red meat's", T.saltFor(wholeChicken) == 5 and T.saltFor(newFood("Base.TurkeyLegs", { ActualWeight = 0.3 })) == 2)
    check("hot-smoke only, never pork", T.isHotOnly(wholeChicken) and T.isHotOnly(rabbit) and not T.isPork(through(wholeChicken, "SaltCuredMeat"))
        and not T.isHotOnly(steak))
    check("a whole bird is timed as a thick cut", T.tubPiece(wholeChicken, 0).timing == 0.4)
    local cornedChicken = T.curedFromTub({ piece = T.tubPiece(wholeChicken, 0), method = "corn", spoiled = 0 }, hours)
    local cornedSteak = T.curedFromTub({ piece = T.tubPiece(steak, 0), method = "corn", spoiled = 0 }, hours)
    check("Corned poultry keeps 3 / 6 days, the steak its script's", cornedChicken.offAge == 3 and cornedChicken.offAgeMax == 6
        and cornedSteak.offAge == nil and cornedChicken.name == "ChickenWhole (Corned)" and cornedChicken.modelIndex == 10
        and T.curedFromTub({ piece = T.tubPiece(rabbit, 0), method = "corn", spoiled = 0 }, hours).modelIndex == 15)
    local frame, beam, gantry, shed = T.HANGERS[102], T.HANGERS[104], T.HANGERS[106], { closed = true }
    check("pork that isn't Country Cured hangs in the Smokehouse only", T.meatRefusal(frame, "Open", pork) == "IGUI_TraditionalPreservationFishMeat_PorkSmokehouse"
        and T.meatRefusal(frame, "Covered", pork) == "IGUI_TraditionalPreservationFishMeat_PorkSmokehouse"
        and T.meatRefusal(shed, "Sheltered", pork) == nil and T.meatRefusal(frame, "Open", curedSteak) == nil)
    local longCuts, longLeg = {}, {}
    T.putInTub(longCuts, T.tubPiece(steak, hours))
    T.putInTub(longCuts, T.tubPiece(rawPork, hours))
    T.putInTub(longLeg, T.tubPiece(rawPork, hours))
    T.putInTub(longLeg, T.tubPiece(leg, hours))
    local kit = { salt = 100, board = true, stone = true }
    check("the short cure refuses a leg, the long one takes it", T.startRefusal(longLeg, "corn", kit) == "LegNeedsLongCure"
        and T.startRefusal(longLeg, "long", kit) == nil and T.startRefusal(longCuts, "corn", kit) == nil)
    local birds = {}
    T.putInTub(birds, T.tubPiece(wholeChicken, hours))
    check("poultry takes the short cure only", T.startRefusal(birds, "long", kit) == "HotOnlyShortCure" and T.startRefusal(birds, "corn", kit) == nil)
    tubWeather(15)
    T.startTub(longCuts, "long", T.getLedger())
    T.startTub(longLeg, "long", T.getLedger())
    check("the long cure: 10 days for cuts, 21 with a leg", longCuts.pressHours == 240 and longLeg.pressHours == 504)
    hours = hours + 240
    T.updateTub(longCuts, tubWeather(15), hours)
    T.updateTub(longLeg, tubWeather(15), hours)
    check("cuts are cured after their 10 days, a leg 10 days into its 21", longCuts.stage == "Done" and longLeg.stage == "Curing"
        and near(longLeg.tubDone, 240))
    hours = hours - 240
    local countryPork = T.curedFromTub({ piece = T.tubPiece(rawPork, 0), method = "long", spoiled = 0 }, hours)
    check("it comes out Country Cured", countryPork:getModData().longCure and countryPork.name == "Pork (Country Cured)")
    local countrySteak = T.curedFromTub({ piece = T.tubPiece(steak, 0), method = "long", spoiled = 0 }, hours)
    local needsShade = "IGUI_TraditionalPreservationFishMeat_CountryCuredSmokehouse"
    check("a frame in the open refuses Country Cured beef, not Corned", T.meatRefusal(frame, "Open", countrySteak) == needsShade
        and T.meatRefusal(frame, "Open", cornedSteak) == nil and T.meatRefusal(shed, "Sheltered", countrySteak) == nil)
    check("in the shade a Frame or Beam takes Country Cured meat, pork too", T.meatRefusal(frame, "Covered", countrySteak) == nil
        and T.meatRefusal(beam, "Sheltered", countrySteak) == nil and T.meatRefusal(beam, "Basement", countryPork) == nil
        and T.meatRefusal(frame, "Covered", countryPork) == nil and T.meatRefusal(frame, "Open", countryPork) == needsShade)
    check("a roofed Gantry does too, an open one not", T.meatRefusal(gantry, "Covered", countrySteak) == nil and T.meatRefusal(gantry, "Covered", countryPork) == nil
        and T.meatRefusal(gantry, "Open", countrySteak) == needsShade and T.meatRefusal(gantry, "Open", cornedSteak) == nil)

    local meatScript = io.open("42/media/scripts/TraditionalPreservationFishMeat_Meat.txt"):read("*a")
    local body = meatScript:match("item SaltCuredMeat%s*{(.-)}")
    local icons = body:match("IconsForTexture = ([^,]+),")
    local count, missing = 0, {}
    for icon in icons:gmatch("[^;]+") do
        count = count + 1
        local file = io.open("42/media/textures/Item_" .. icon .. ".png", "rb")
        if file then file:close() else table.insert(missing, icon) end
    end
    check("SaltCuredMeat has an icon for each cut", count == #T.MEAT_CUTS and #missing == 0)
    local models = body:match("WorldStaticModelsByIndex = ([^,]+),")
    check("SaltCuredMeat has a model for each cut", select(2, models:gsub("[^;]+", "")) == #T.MEAT_CUTS)
    check("no recipe salts or presses meat now: the tub does", not meatScript:find("craftRecipe PackMeatInSalt", 1, true)
        and not meatScript:find("Tags = SaltingTub", 1, true))
end)()

-- Charque, phase 3c: Salt Cured meat sun dried on the frames
;(function()
    check("nothing at freezing, full from 25 C", T.charqueWarmRate(0) == 0 and T.charqueWarmRate(-5) == 0
        and T.charqueWarmRate(25) == 1 and T.charqueWarmRate(35) == 1 and near(T.charqueWarmRate(10), 0.4))
    check("still air dries at 0.65, a good breeze at 1.2", near(T.charqueWindRate(0), 0.65) and near(T.charqueWindRate(T.WIND_GOOD), 1.2)
        and near(T.charqueWindRate(1), 1.2) and T.charqueWindRate(nil) == 1)
    local HOT = { temperature = 30, humidity = 0.4, precipitation = 0, wind = T.WIND_GOOD }
    local sun = T.newLedger(0)
    T.advance(sun, 10, HOT)
    check("hot sun and a breeze dry charque at 1.2", near(sun.charque, 12) and near(sun.charqueCovered, 12))
    check("indoors at 0.65 with no wind", near(sun.charqueSheltered, 6.5))
    local winter = T.newLedger(0)
    T.advance(winter, 10, { temperature = -3, humidity = 0.4, precipitation = 0 })
    check("winter dries no charque", winter.charque == 0 and winter.charqueCovered == 0 and winter.charqueSheltered == 0)
    T.advance(sun, 16, { temperature = 30, humidity = 0.4, precipitation = 1, wind = 0.5 })
    check("rain counts its hours and stops the open frame", near(sun.charqueRain, 6) and near(sun.charque, 12) and sun.charqueCovered > 12)
    local snow = T.newLedger(0)
    T.advance(snow, 5, { temperature = -2, humidity = 0.4, precipitation = 1, isSnow = true })
    check("snow isn't rain", snow.charqueRain == 0)

    -- A Corned cut hung alone at place; update brings it up to now there.
    local function stack(place)
        local rack, piece = hang(newFood(T.CURED_MEAT, {}), place)
        piece.update = function() step(rack, place) end
        return piece
    end
    local shared = T.getLedger()
    local open, covered, indoors = stack("Open"), stack("Covered"), stack("Sheltered")
    check("a meat piece hangs as meat", open.state.style == T.STYLE_MEAT and open.state.dried == 0)
    shared.charque, shared.charqueCovered, shared.charqueSheltered = shared.charque + 60, shared.charqueCovered + 60, shared.charqueSheltered + 30
    shared.dryCureRoom, shared.underCureRoom = shared.dryCureRoom + 20, shared.underCureRoom + 0.1
    shared.dryCure, shared.underCure = shared.dryCure + 99, shared.underCure + 0.5
    for _, piece in ipairs({ open, covered, indoors }) do piece.update() end
    check("each place reads its own total", open.state.dried == 60 and covered.state.dried == 60)
    check("in a room there is no charque: Corned meat dry cures, under-salted (0.4.15)", near(indoors.state.dried, 20)
        and near(indoors.state.underSpoiled, 0.1) and T.dryCuring(indoors.state) and not T.dryCuring(covered.state)
        and near(T.pieceProgress(indoors), 20 / indoors.state.cureNeed))
    check("half way is half the bar", near(T.pieceProgress(open), 0.5))
    shared.charqueRain = shared.charqueRain + T.CHARQUE_RAIN_HOURS
    for _, piece in ipairs({ open, covered }) do piece.update() end
    check("a day's rain takes a tenth back on an open frame", near(open.state.dried, 54))
    check("not under a roof", covered.state.dried == 60)
    shared.saltSpoil = shared.saltSpoil + T.SALT_SPOIL_HOURS / 4
    covered.update()
    check("a muggy season doesn't spoil it under a roof (moving air)", covered.state.spoiled == 0)
    shared.charqueCovered = shared.charqueCovered + 100
    covered.update()
    check("done stops at the end", T.pieceProgress(covered) == 1 and T.pieceDone(covered))

    local status = T.charqueStatus({ dried = 60 }, { charqueRate = 1.2, wetness = 0 })
    check("the popup's time left goes by the rate", near(status.progress, 0.5) and near(status.hoursLeft, 50))
    check("wet open charque says rain", T.charqueStatus({}, { charqueRate = 0, wetness = 0.5 }).reason == "Rain")
    check("frozen says too cold", T.charqueStatus({ place = "Covered" }, { charqueCoveredRate = 0, wetness = 0 }).reason == "TooCold")
    check("hot sun is the best word", T.charqueTemperatureWord(30) == "IGUI_TraditionalPreservationFishMeat_TempHotGood"
        and T.charqueTemperatureWord(-1) == "IGUI_TraditionalPreservationFishMeat_TempTooCold")

    check("one stack is one kind", T.hangMethod(T.CURED_MEAT) == "meat" and T.hangMethod("TraditionalPreservationFishMeat.SaltPressedFish") == "salt"
        and T.hangMethod("TraditionalPreservationFishMeat.GuttedFish") == "cold")

    local steak = newFood("Base.Steak", { Calories = 220, Proteins = 31.62, Lipids = 9.35, BaseHunger = -0.4, HungChange = -0.4, ActualWeight = 0.3 })
    steak.displayName = "Steak "
    local cured = through(steak, "SaltCuredMeat")
    local charque = driedFrom(cured, newFood("TraditionalPreservationFishMeat.Charque", {}))
    check("charque is named for its animal", charque.name == "Beef Charque" and charque.modelIndex == 1)
    check("about half the raw weight", near(charque.values.ActualWeight, 0.3 * keptShare * 0.55))
    check("it keeps 90% of the food, 70% of the bulk", near(charque.values.Calories, 198) and near(charque.values.HungChange, -0.28))
    local soaked = through(charque, "SoakedCharque")
    check("soaking gives the bulk back", near(soaked.values.HungChange, -0.4) and soaked.name == "Beef Charque (Soaked)")

    check("cured meat can be rinsed", T.canRinse(cured))
    local rinsedCured = newFood(T.CURED_MEAT, {})
    rinsedCured.displayName = "Steak "
    T.carry(steak, rinsedCured)
    rinsedCured.thirst = 20
    T.rinse(rinsedCured)
    check("the rinse stays out of the name", rinsedCured.name == "Steak (Corned)" and near(rinsedCured.thirst, 20 * T.RINSED_THIRST))
    local rinsedCharque = newFood("TraditionalPreservationFishMeat.Charque", {})
    T.carry(rinsedCured, rinsedCharque)
    local rinsedSoaked = newFood("TraditionalPreservationFishMeat.SoakedCharque", {})
    rinsedSoaked.thirst = 10
    T.carry(rinsedCharque, rinsedSoaked)
    check("rinsed meat soaks less salty", near(rinsedSoaked.thirst, 10 * T.RINSED_THIRST) and rinsedSoaked:getModData().rinsed)

    T.CHARQUE_ON = false
    instanceof = function(_, name) return name == "Food" end
    check("off, the frame refuses meat and the tub too", T.fishRefusal(T.CURED_MEAT) == "IGUI_TraditionalPreservationFishMeat_CharqueOff"
        and T.tubItemRefusal(newFood("Base.Beef", { ActualWeight = 0.5 })) == "CharqueOff")
    check("fish is untouched", T.fishRefusal("TraditionalPreservationFishMeat.SaltPressedFish") == nil
        and T.tubItemRefusal(newFood(T.GUTTED_FISH, { ActualWeight = 1 })) == nil)
    instanceof = nil
    T.CHARQUE_ON = true

    local meatScript = io.open("42/media/scripts/TraditionalPreservationFishMeat_Meat.txt"):read("*a")
    local fishScript = io.open("42/media/scripts/TraditionalPreservationFishMeat.txt"):read("*a")
    local function takes(hanger, place, fullType)
        return T.rackRefusal({}, hanger, place, newFood(fullType, { ActualWeight = 0.5 }))
    end
    check("Corned meat hangs on every rack in the open, and in the Smokehouse", takes(T.HANGERS[102], "Open", T.CURED_MEAT) == nil
        and takes(T.HANGERS[104], "Open", T.CURED_MEAT) == nil and takes(T.HANGERS[106], "Open", T.CURED_MEAT) == nil
        and takes(T.CHAMBER_HANGER, "Smokehouse", T.CURED_MEAT) == nil)
    check("salt fish too", takes(T.HANGERS[102], "Open", T.PRESSED_FISH) == nil and takes(T.CHAMBER_HANGER, "Smokehouse", T.PRESSED_FISH) == nil)
    check("but not cold drying in the Smokehouse: it needs moving air", takes(T.CHAMBER_HANGER, "Smokehouse", T.GUTTED_FISH)
        == T.REFUSALS.noColdIndoors and takes(T.HANGERS[102], "Open", T.GUTTED_FISH) == nil)
    check("no hang recipe is left: the racks and the Smokehouse hang from their menus",
        not meatScript:find("craftRecipe HangMeatToDry", 1, true) and not fishScript:find("craftRecipe HangFishTo", 1, true))
    for _, stage in ipairs({ "Charque", "SoakedCharque" }) do
        local body = meatScript:match("item " .. stage .. "%s*{(.-)}")
        local count, missing = 0, {}
        for icon in body:match("IconsForTexture = ([^,]+),"):gmatch("[^;]+") do
            count = count + 1
            local file = io.open("42/media/textures/Item_" .. icon .. ".png", "rb")
            if file then file:close() else table.insert(missing, icon) end
        end
        check(stage .. " has an icon for each cut", count == #T.MEAT_CUTS and #missing == 0)
    end
    check("charque can't be eaten unsoaked", meatScript:match("item Charque%s*{(.-)}"):find("CantEat = true", 1, true) ~= nil)
    check("nor can stockfish", fishScript:match("item ColdDriedFish%s*{(.-)}"):find("CantEat = true", 1, true) ~= nil)
    check("Salt Dried fish still can", not fishScript:match("item SaltDriedFish%s*{(.-)}"):find("CantEat", 1, true))
    check("the rinse gives back what went in", fishScript:find("TraditionalPreservationFishMeat.SaltCuredMeat = TraditionalPreservationFishMeat.SaltCuredMeat", 1, true) ~= nil)
end)()

-- 6b: what comes out of the Smokehouse, piece by piece (F.smokedItem)
;(function()
    local oldInstance = instanceItem
    instanceItem = function(fullType) return newFood(fullType, {}) end
    local meatScript = io.open("42/media/scripts/TraditionalPreservationFishMeat_Meat.txt"):read("*a")
    local fishScript = io.open("42/media/scripts/TraditionalPreservationFishMeat.txt"):read("*a")
    local function cut(fullType, values, longCure)
        local raw = newFood(fullType, values)
        local cured = through(raw, "SaltCuredMeat")
        cured:getModData().longCure = longCure
        return cured
    end
    local porkValues = { Calories = 300, Proteins = 40, Lipids = 15, BaseHunger = -0.6, HungChange = -0.6, ActualWeight = 0.5 }
    local pork = cut("Base.Pork", porkValues, false)
    local ham = T.smokedItem(pork, { stackId = 1 }, T.HOT_FISH, T.HOT_MEAT)
    check("hot smoked pork is vanilla's Ham with the cut's food", ham.fullType == "Base.Ham" and near(ham.values.Calories, 300)
        and near(ham.values.ActualWeight, pork.values.ActualWeight * 0.78) and ham.name == nil)
    local beef = cut("Base.Beef", { Calories = 440, BaseHunger = -0.8, HungChange = -0.8, ActualWeight = 0.5 }, false)
    check("hot smoked beef is ours", T.smokedItem(beef, {}, T.HOT_FISH, T.HOT_MEAT).name == "Beef (Hot Smoked)")
    local smoked = T.smokedItem(beef, { underSpoiled = 0.5 }, T.COLD_FISH_OUT, T.DRY_CURED, false)
    check("Corned beef dried in smoke is Beef (Cold Smoked), half its keeping gone", smoked.name == "Beef (Cold Smoked)" and near(smoked.age, 60))
    local longBeef = cut("Base.Beef", { Calories = 440, BaseHunger = -0.8, HungChange = -0.8, ActualWeight = 0.5 }, true)
    local aired = T.smokedItem(longBeef, { underSpoiled = 0.5 }, T.COLD_FISH_OUT, T.DRY_CURED, true)
    check("Country Cured beef with no smoke is Beef (Dry Cured), and the stack's under-salting isn't its own", aired.name == "Beef (Dry Cured)"
        and aired.fullType == T.DRY_CURED and aired.age == 0 and near(aired.values.Calories, 396))
    check("Beef (Dry Cured)'s tooltip has no smoke in it, Beef (Cold Smoked)'s has; both start ageing", aired.tooltip == "Tooltip_TraditionalPreservationFishMeat_AirDried_0"
        and smoked.tooltip == "Tooltip_TraditionalPreservationFishMeat_DryCured_0")
    check("ageing counts from the age it came down with", smoked:getModData().agedFrom == smoked.age and aired:getModData().agedFrom == 0)
    local rotten = T.smokedItem(beef, { underSpoiled = 1.2 }, T.COLD_FISH_OUT, T.DRY_CURED, true)
    check("under-salted meat that rots comes down as the Beef (Corned) that was hung, rotten", rotten.fullType == T.CURED_MEAT
        and rotten.name == "Beef (Corned)" and rotten.age == 180 and near(rotten.values.ActualWeight, beef.values.ActualWeight)
        and near(rotten.values.Calories, 440))
    check("a Country Cured piece in the same stack is spared", T.smokedItem(longBeef, { underSpoiled = 1.2 }, T.COLD_FISH_OUT, T.DRY_CURED, true).name == "Beef (Dry Cured)")
    local pressed = newFood("TraditionalPreservationFishMeat.SaltPressedFish", { Calories = 200, ActualWeight = 1 })
    pressed:getModData().fishName = "Walleye"
    local rottenFish = T.rottenStage(pressed)
    check("a rotted salt stack's fish is still the pressed fish", rottenFish.fullType == pressed.fullType and rottenFish.age == 180
        and rottenFish:getModData().fishName == "Walleye")
    local kept = T.rottenStage(pressed, { stackId = 12, style = T.STYLE_SALT_HALF })
    check("and keeps its stack, so the station counts and draws it with the rest", kept:getModData().stackId == 12
        and kept:getModData().style == T.STYLE_SALT_HALF)
    local leg = cut(T.LEG_OF_PORK, { Calories = 1500, BaseHunger = -3, HungChange = -3, ActualWeight = 2.5 }, true)
    local countryHam = T.smokedItem(leg, {}, T.COLD_FISH_OUT, T.DRY_CURED, false)
    check("a leg dried in smoke is a Smoked Country Ham, an item of its own", countryHam.fullType == T.COUNTRY_HAM
        and countryHam.name == "Smoked Country Ham" and near(countryHam.values.Calories, 1350))
    check("air dried, a Country Ham", T.smokedItem(leg, {}, T.COLD_FISH_OUT, T.DRY_CURED, true).name == "Country Ham")
    check("a leg is never vanilla's Ham", T.smokedItem(leg, {}, T.HOT_FISH, T.HOT_MEAT).fullType == T.HOT_MEAT)
    local fish = newFood("TraditionalPreservationFishMeat.SaltPressedFish", { Calories = 200, ActualWeight = 1 })
    check("fish is as before", T.smokedItem(fish, {}, T.COLD_FISH_OUT, T.DRY_CURED, false).fullType == T.COLD_FISH_OUT)
    check("the Country Ham keeps half a year to a year", meatScript:match("item CountryHam%s*{(.-)}"):find("DaysFresh = 180,%s*DaysTotallyRotten = 365") ~= nil)
    check("stockfish keeps a year, rotten at a year and a half", fishScript:match("item ColdDriedFish%s*{(.-)}"):find("DaysTotallyRotten = 540", 1, true) ~= nil)
    instanceItem = oldInstance
end)()

H.done()
