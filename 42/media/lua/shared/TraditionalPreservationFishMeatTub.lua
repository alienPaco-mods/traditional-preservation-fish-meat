-- Traditional Preservation (Fish & Meat): what this mod cures in TP Core's Salting Tub (the tub is Core's since 0.1.82,
-- SaltingTub.lua; it was this mod's crafting station, then its own Lua station from 0.4.66). Two kinds of batch, fish
-- and meat, never both: the first piece in decides (Core's rule, by kind). Pieces go in raw: fish whole up to
-- MIN_SLICE_WEIGHT (a small fish keeps its guts, ripped out once it is dry), gutted, halved or as fillets; a whole fish
-- heavier than that is gutted first (Gut Fish), and one over SALT_WHOLE_MAX split. Meat as vanilla cuts it. Its start
-- rows salt the lot (each piece's F.saltFor): Cure Fish, Corn the Meat (the short cure) or Country Cure (the long one).
-- The cure runs by the tub's place on the ledger's tubCure totals (F.pressDone), the warm and long cure spoil it
-- (F.cureSpoiled), and the cured pieces wait in the tub until taken out. The F.tub* names below are kept for this
-- mod's callers and pass on to Core's. Required by TraditionalPreservationFishMeat.lua.
TraditionalPreservationFishMeat = TraditionalPreservationFishMeat or {}
local F = TraditionalPreservationFishMeat
local SaltingTub = require "TraditionalPreservationCore/SaltingTub"
local FluidAgeing = require "TraditionalPreservationCore/FluidAgeing"
local Tiles = require "TraditionalPreservationFishMeat/Tiles"

F.TUB_KEY = SaltingTub.KEY
F.TUB_BOARD = SaltingTub.BOARD
F.TUB_STONE = SaltingTub.STONE
F.TUB_SALT_XP = SaltingTub.SALT_XP

-- The start rows, in menu order: the kind of batch each takes, and the cured item it gives.
F.TUB_METHODS = { "fish", "corn", "long" }
F.TUB_METHOD = {
    fish = { kind = "fish", cured = F.PRESSED_FISH },
    corn = { kind = "meat", cured = F.CURED_MEAT },
    long = { kind = "meat", cured = F.CURED_MEAT, countryCure = true },
}

-- "fish", "meat", or nil for anything the tub doesn't take.
function F.tubKindOf(item)
    local fullType = item:getFullType()
    if F.isMeatCut(fullType) then return "meat" end
    if F.COLD_FISH[fullType] or item:hasTag(ItemTag.FISH_MEAT) then return "fish" end
    return nil
end

-- Why this item can't go in any tub, or nil: "NotForTub", "Spoilt" (rotten, frozen or cooked), "GutFirst",
-- "SplitFirst", "CharqueOff".
function F.tubItemRefusal(item)
    local kind = instanceof(item, "Food") and F.tubKindOf(item)
    if not kind then return "NotForTub" end
    if item:isRotten() or item:isFrozen() or item:isCooked() or item:isBurnt() then return "Spoilt" end
    if kind == "meat" and not F.CHARQUE_ON then return "CharqueOff" end
    if F.hasGuts(item) then return "GutFirst" end
    if F.tooBigToSaltWhole(item) then return "SplitFirst" end
    return nil
end

F.tubStage = SaltingTub.stage
F.tubCount = SaltingTub.count
F.tubWeight = SaltingTub.weight
F.tubSalt = SaltingTub.salt
F.tubPressed = SaltingTub.pressed
F.unsealTubRefusal = SaltingTub.unsealRefusal
F.unsealTub = SaltingTub.unseal
F.unpackTub = SaltingTub.unpack
F.putInTub = SaltingTub.put
F.tubPieceAge = SaltingTub.pieceAge
F.takeFromTub = SaltingTub.take
F.tubOf = SaltingTub.of
F.isTub = SaltingTub.isTub

-- Why a piece of this kind and weight can't go in this tub now, or nil: "Busy", "Mixed", "Full", "Pressed".
F.tubRefusal = SaltingTub.refusal

local FOOD_FIELDS = { "Calories", "Proteins", "Lipids", "Carbohydrates", "BaseHunger", "HungChange" }

-- A modData value, tables copied through.
local function copyValue(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, inner in pairs(value) do copy[key] = copyValue(inner) end
    return copy
end

-- An item kept in a station's record (the tub's, a rack's) instead of as an item: everything F.carry and the rules
-- read off it, and the hour it went in. F.keptItem stands in for it; F.itemFromKept makes it again. A raw piece's frost
-- is brought up to the hour it goes in and then left behind: the station keeps its time from here, and the piece
-- that comes out again starts a new frost record.
function F.keptPiece(item, hour)
    if item:getModData()[F.FROST_KEY] then F.keepFrozen(item, hour) end
    local piece = { fullType = item:getFullType(), age = item:getAge(), hour = hour, food = {},
        weight = item:getActualWeight(), customWeight = item:isCustomWeight(), name = item:getDisplayName(),
        modelIndex = item:getModelIndex(), uncut = item:hasTag(ItemTag.UNCUT_FISH), data = copyValue(item:getModData()),
        cooked = item:isCooked() or nil }
    for _, field in ipairs(FOOD_FIELDS) do piece.food[field] = item["get" .. field](item) end
    piece.data[F.FROST_KEY] = nil
    return piece
end

-- An item as the tub keeps it: a kept piece, with its weight in the tub (as it weighed packed in salt: a vanilla
-- fillet by its food, F.packedWeight), the weight that sets the cure's hours (F.timingWeight's, packed) and its salt
-- (F.saltFor).
function F.tubPiece(item, hour)
    local piece = F.keptPiece(item, hour)
    piece.kind, piece.tubWeight, piece.salt = F.tubKindOf(item), F.packedWeight(item), F.saltFor(item)
    piece.joint = F.isJoint(item) or nil
    piece.leg, piece.pork, piece.hotOnly = F.isLeg(item), F.PORK_INDICES[F.cutIndex(item) or -1] == true, F.isHotOnly(item)
    piece.timing = F.TIMING_WEIGHTS[F.cutIndex(item) or -1] or piece.tubWeight
    return piece
end

-- A kept piece standing in for the item it was, for F.carry and the rules that read an item.
function F.keptItem(piece)
    local stored = {}
    function stored:getFullType() return piece.fullType end
    function stored:getModData() return piece.data end
    function stored:getActualWeight() return piece.weight end
    function stored:isCustomWeight() return piece.customWeight end
    function stored:getDisplayName() return piece.name end
    function stored:getModelIndex() return piece.modelIndex end
    function stored:hasTag(tag) return tag == ItemTag.UNCUT_FISH and piece.uncut end
    function stored:getAge() return piece.age end
    function stored:isCooked() return piece.cooked == true end
    for _, field in ipairs(FOOD_FIELDS) do
        stored["get" .. field] = function() return piece.food[field] end
    end
    return stored
end

-- Why a start row can't start, or nil (Core's checks with this mod's: "WrongKind", "LegNeedsLongCure",
-- "HotOnlyShortCure"). have: what the player has in reach { salt = uses, board, stone }.
F.startRefusal = SaltingTub.startRefusal

-- Hours a batch takes at full speed: the heaviest piece's (F.pressHours, F.meatPressHours), the long cure's own.
function F.tubHours(tub, method)
    local heaviest, leg = 0, false
    for _, piece in ipairs(tub.pieces) do
        heaviest = math.max(heaviest, piece.timing)
        leg = leg or piece.leg or piece.joint
    end
    if F.TUB_METHOD[method].countryCure then return F.longCureHours(leg) end
    return tub.kind == "meat" and F.meatPressHours(heaviest) or F.pressHours(heaviest)
end

-- Salts and weighs down a packed tub: the cure starts, marked on the ledger at the tub's place (Core's start, then
-- this mod's fields: startCure).
function F.startTub(tub, method, ledger)
    SaltingTub.start(tub, method, ledger)
end

-- Brings a curing tub up to now at its place (tub.place, the World's last look).
function F.updateTub(tub, ledger, now)
    SaltingTub.update(tub, now, ledger)
end

-- The cure's own fields, as Core's start lays the board and stone on: the hours it takes, whether it is the long
-- cure, and its marks on the ledger. The pieces' ages stay behind: a cured piece starts fresh (less what a warm cure
-- takes), as it always has.
local function startCure(tub, method, ledger)
    tub.pressHours = F.tubHours(tub, method.id)
    tub.countryCure = F.TUB_METHOD[method.id].countryCure == true
    tub.tubDone = 0
    F.markTub(tub, ledger or F.getLedger())
end

-- Hours of cure since the last look; true once it has had them all.
local function updateCure(tub, _, ledger)
    ledger = ledger or F.getLedger()
    tub.tubDone = F.pressDone(tub, ledger)
    F.mark(tub, ledger, { "tubCure" })
    return tub.tubDone >= tub.pressHours
end

-- Once done, what a warm or long cure took from the batch's keeping.
local function cureDone(tub, _, ledger)
    tub.spoiled = F.cureSpoiled(tub, ledger or F.getLedger())
end

-- The temperature the tub's cure goes by at its place (the ledger's tubCure totals): the hour's in the open, under a
-- roof or in the Smokehouse, Core's figure in a room or a basement.
local function tubTemperature(ledger, place)
    if place == "Sheltered" or place == "AiredRoom" or place == "Basement" then return F.ownTemperature(ledger, place) end
    return ledger.temperature or 0
end

-- The window's and menu's reading of a tub: its place and temperature, and while it cures, the cure's progress.
function F.tubStatus(tub)
    local ledger = F.getLedger()
    local place = F.placeWord(tub)
    local status = { place = place, temperature = tubTemperature(ledger, place), stage = SaltingTub.stage(tub) }
    if status.stage == "Curing" then
        for key, value in pairs(F.pressStatus(tub, ledger)) do status[key] = value end
    end
    return status
end

-- What shows in an uncovered tub: fish (nil), or the meat on top, the last put in (a tub holds fish or meat, and
-- cuts of any kind together). A leg always shows: it fills the tub.
function F.tubMeat(tub)
    local pieces = tub.pieces or {}
    local last = pieces[#pieces]
    if not last or last.kind ~= "meat" then return nil end
    for _, piece in ipairs(pieces) do
        if piece.leg then return "leg" end
    end
    return last.pork and "pork" or "meat"
end

-- The overlay of a tub being packed, this mod's art: the top layer of fish, or the meat.
local function tubLook(tub, face)
    local meat = F.tubMeat(tub)
    return F.spriteName((meat and Tiles.TUB_MEAT[meat] or Tiles.TUB_FILLED) + face)
end

-- A kept piece as an item again (the raw piece Unpack gives back, as it went in and aged since).
function F.itemFromKept(piece)
    local item = instanceItem(piece.fullType)
    for _, field in ipairs(FOOD_FIELDS) do item["set" .. field](item, piece.food[field]) end
    item:setActualWeight(piece.weight)
    item:setCustomWeight(piece.customWeight == true)
    if piece.name ~= item:getDisplayName() then
        item:setName(piece.name)
        item:setCustomName(true)
    end
    local modData = item:getModData()
    for key, value in pairs(piece.data or {}) do modData[key] = copyValue(value) end
    if piece.modelIndex and piece.modelIndex >= 0 then item:setModelIndex(piece.modelIndex) end
    if piece.cooked then item:setCooked(true) end
    item:setAge(piece.age)
    return item
end

-- A taken piece, cured: Salt Cured fish, or Corned or Country Cured meat, with its food and name from what went in
-- (F.carry), a light brine's days for poultry and rabbit, the warm cure's share off its keeping, and the days it has
-- waited in the tub since the cure ended, at vanilla's pace.
function F.curedFromTub(taken, now)
    local method = F.TUB_METHOD[taken.method]
    local cured = instanceItem(method.cured)
    F.carry(F.keptItem(taken.piece), cured)
    if cured:getFullType() == F.CURED_MEAT and F.isHotOnly(cured) then
        cured:setOffAge(F.HOT_ONLY_DAYS[1])
        cured:setOffAgeMax(F.HOT_ONLY_DAYS[2])
    end
    local spoiled = taken.spoiled
    local age = 0
    if spoiled > 0 then
        cured:getModData().cureSpoiled = spoiled
        age = spoiled >= 1 and cured:getOffAgeMax() or cured:getOffAge() * spoiled
    end
    if method.countryCure then
        cured:getModData().longCure = true
        F.rename(cured)
    end
    local waited = taken.doneHour and now and math.max(now - taken.doneHour, 0) / 24 * FluidAgeing.foodRotSpeed() or 0
    cured:setAge(age + waited)
    return cured
end

-- The two kinds and their start rows, on TP Core's Salting Tub.
local function startRow(id, rule)
    return { id = id, cured = F.TUB_METHOD[id].cured, startRefusal = rule, hours = function(tub) return F.tubHours(tub, id) end }
end

-- A row's own rule: a piece it can't take.
local function refusedBy(field, word)
    return function(tub)
        for _, piece in ipairs(tub.pieces) do
            if piece[field] then return word end
        end
    end
end

for _, kindId in ipairs({ "fish", "meat" }) do
    local methods = kindId == "fish" and { startRow("fish") }
        or { startRow("corn", refusedBy("leg", "LegNeedsLongCure")), startRow("long", refusedBy("hotOnly", "HotOnlyShortCure")) }
    SaltingTub.kind({
        id = kindId,
        owner = "FishMeat",
        capacity = { weight = F.TUB_CAPACITY, pieces = F.TUB_MAX_ITEMS },
        -- The cells' pattern by what the tub holds (tools/cell_patterns.py in TP Core).
        pattern = "media/textures/TPCell_" .. (kindId == "fish" and "Fish" or "Meat") .. ".png",
        takes = function(item) return F.tubKindOf(item) == kindId end,
        -- Spoilt pieces aren't offered at all.
        listed = function(item) return instanceof(item, "Food") and F.tubItemRefusal(item) ~= "Spoilt" end,
        refusal = F.tubItemRefusal,
        packedWeight = F.packedWeight,
        piece = F.tubPiece,
        unpacked = F.itemFromKept,
        methods = methods,
        start = startCure,
        update = updateCure,
        done = cureDone,
        status = F.tubStatus,
        output = F.curedFromTub,
        look = tubLook,
    })
end

