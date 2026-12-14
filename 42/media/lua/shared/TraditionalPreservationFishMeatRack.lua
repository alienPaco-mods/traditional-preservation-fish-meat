-- Traditional Preservation (Fish & Meat): what this mod hangs on TP Core's racks, the Drying Frame, the Hanging Beam and
-- the Gantry, and in its Smokehouse (the racks are Core's since 0.1.85, Rack.lua; they were this mod's, ROADMAP section
-- 12, a CraftLogic recipe a stack before that). Each piece hangs on its own: its item kept as the tub keeps one
-- (F.keptPiece), and its own clock, the state a stack used to keep (dried, spoiled, its marks on the ledger, its look),
-- so the drying rules are the stacks' own, run a piece at a time: F.saltStep, F.coldStep, F.charqueStep. Core keeps the
-- record, the room, the ids, the stalled hours and the hour a piece finished; taking a piece makes what the stack's
-- recipe made (F.rackOutput). The F.rack* names below are kept for this mod's callers and pass on to Core's.
-- Required by TraditionalPreservationFishMeat.lua.
TraditionalPreservationFishMeat = TraditionalPreservationFishMeat or {}
local F = TraditionalPreservationFishMeat
local FluidAgeing = require "TraditionalPreservationCore/FluidAgeing"
require "TraditionalPreservationFishMeatSmokehouse"   -- F.startSmoke, F.smokeStep, F.smokedItem
local Smokehouse = require "TraditionalPreservationCore/Smokehouse"
local Rack = require "TraditionalPreservationCore/Rack"
local Tiles = require "TraditionalPreservationFishMeat/Tiles"

F.RACK_KEY = Rack.KEY
F.RACK_LIMITS = Rack.LIMITS

-- What each way of hanging needs and gives, by F.hangMethod: the hours at a rate of 1 (read when asked: the sandbox
-- sets them), the step that brings a piece up to now, its looks and what comes off.
local METHODS = {
    salt = { hours = function() return F.DRY_HOURS end, step = function(state, ledger) F.saltStep(state, ledger) end,
        output = F.SALT_DRIED, styles = function() return F.pickStyle(F.SALT_STYLES) end, smoke = true },
    cold = { hours = function() return F.COLD_DRY_HOURS end, step = function(state, ledger) F.coldStep(state, ledger) end,
        output = F.COLD_DRIED, styles = function() return F.pickStyle(F.COLD_STYLES) end },
    meat = { hours = function(state) return F.meatHours(state) end, step = function(state, ledger) F.charqueStep(state, ledger) end,
        output = F.CHARQUE, styles = function() return F.STYLE_MEAT end, smoke = true, isMeat = true },
    -- In the Smokehouse only: links that dry nothing, only take smoke (blood sausage) or a hot run (Fresh Sausage),
    -- on the sausages' own code (TraditionalPreservationFishMeatBlood.lua).
    sausage = { step = function() end, styles = function() return F.STYLE_MEAT end, sausage = true },
    freshSausage = { step = function() end, styles = function() return F.STYLE_MEAT end, sausage = "pork" },
}
F.RACK_METHODS = METHODS

F.rackCount = Rack.count
F.rackWeight = Rack.weight

-- Whether this mod hangs the item at all: salt or gutted fish, Corned or Country Cured meat, a link.
local function takes(item)
    return F.fishRefusal(item:getFullType()) ~= F.REFUSALS.needsPressed
end

-- Why this mod's piece can't hang on this rack, as a translation key (F.REFUSALS), or nil: the item, then the place.
local function itemRefusal(item, hanger, place)
    local fullType = item:getFullType()
    local refusal = F.fishRefusal(fullType) or F.sausageRefusal(hanger, item)
    if refusal then return refusal end
    local method = F.hangMethod(fullType)
    if method == "meat" then refusal = F.meatRefusal(hanger, place, item) end
    if method == "cold" then refusal = F.coldRefusal(place) end
    return refusal
end

-- Core's room words as this mod's keys.
local ROOM_REFUSALS = { TooHeavy = F.REFUSALS.tooHeavy, Full = F.REFUSALS.frameFull }

-- Why this item can't hang on this rack now, as a translation key (F.REFUSALS), or nil. hanger is the rack's
-- (F.hangerOf), place where it stands (Weather.placeOf). The item first, then the place, then the room (Core's).
function F.rackRefusal(rack, hanger, place, item)
    local refusal = itemRefusal(item, hanger, place)
    if refusal then return refusal end
    local word = Rack.refusal(rack, hanger, place, item)
    return word and (ROOM_REFUSALS[word] or word) or nil
end

-- An ArrayList of one, for the stack code that reads its pieces from one (F.startSmoke).
local function listOf(item)
    return { size = function() return 1 end, get = function() return item end }
end

-- A piece as this mod hangs it at place: kept, its clock started as a stack's was (startStack and the method's
-- OnStart), marked on the ledger from now. Core gives it its id on the rack (Rack.hang).
local function newPiece(item, place, now, ledger)
    ledger = ledger or F.getLedger()
    local piece = F.keptPiece(item, now)
    piece.method = F.hangMethod(piece.fullType)
    local method = METHODS[piece.method]
    local state = {}
    -- A sausage's counters first: its start clears the state it is given.
    if method.sausage then
        F.startSausageSmoke(state, listOf(item), now, FluidAgeing.foodRotSpeed(), method.sausage == "pork" and "pork" or nil)
    end
    state.dried, state.spoiled, state.stackId, state.place = 0, piece.data.cureSpoiled or 0, now, place
    F.markStack(state, ledger)
    F.mark(state, ledger, { "thaw" })
    if method.smoke then F.startSmoke(state, listOf(F.keptItem(piece)), method.isMeat == true) end
    F.resumeHung(piece, state, item)
    state.style = method.styles()
    piece.state = state
    return piece
end

-- Hangs an item at place, with an id of its own on this rack (pieces are taken by id: a queue of takes doesn't
-- shift). Returns the piece.
function F.hangPiece(rack, item, place, ledger, now)
    return Rack.hang(rack, item, place, now, ledger)
end

-- A sausage's share: its smoke (or hot run) against its need, full once smoked or once it went stale (at the last
-- look), as its stack's bar was (F.sausageProgress, without the wait for the World).
local function sausageShare(piece)
    local state = piece.state
    if state.smokedAt or state.staleAt and (piece.lastLook or 0) >= state.staleAt then return 1 end
    local smoke, need = F.sausageSmoke(state)
    return math.min(smoke / need, F.SHED_WAIT)
end

-- A piece's share done (0 to 1; a rotten one counts as done), and whether it rotted.
function F.pieceProgress(piece)
    local state = piece.state
    if METHODS[piece.method].sausage then return sausageShare(piece), false end
    if F.stackRotten(state) then return 1, true end
    return F.stackProgress(state, METHODS[piece.method].hours(state)), false
end

F.pieceDone = Rack.done

-- Brings one of this mod's pieces up to now at place, the rack's place at this look (Core's Rack.update runs it for
-- each piece not done, then counts a piece that didn't dry at all since the last look as stalled: drying keeps food,
-- standing still doesn't; F.earlyOutput no longer reads them, the spoiling counts them). In the Smokehouse (place
-- Smokehouse.PLACE) each piece also counts the joined Stone Hearth's fire (fire, its fireModData, or nil: F.smokeStep,
-- its own stoked run and smoke) and is done once its cook is (F.hotDone); a sausage notes when its smoke was done
-- (F.sausageSmokeStep). Returns whether it dried.
local function updatePiece(piece, place, now, fire, ledger, fireside)
    ledger = ledger or F.getLedger()
    local inShed = place == Smokehouse.PLACE
    local state, before = piece.state, piece.state.dried
    local method = METHODS[piece.method]
    state.place = place
    -- By a fire (TP Core's Rack.now notes it, fireside): the share of the stretch since the last look it stood by the
    -- fire noted then counts at the fire's warmth (F.placeGain); noted afresh for the next stretch once done.
    local noteFire = F.notePieceFire(state, not inShed and fireside or nil, piece.lastLook or piece.hour or now, now)
    -- The hours above freezing since the last look, read before the step (its place's; F.thawedStalled below).
    local thawed = F.placeGain(state, ledger, "thaw", F.ledgerPlace(state))
    F.mark(state, ledger, { "thaw" })
    method.step(state, ledger)
    if inShed then F.smokeStep(state, fire, ledger) end
    if method.sausage then F.sausageSmokeStep(state, now) end
    if inShed and not method.sausage and F.hotDone(state) then state.cooked = true end
    -- Standing still ages a piece as raw food on a shelf in the same place (F.rawAgeRate: vanilla's pace at 20 C, a
    -- fridge's at 4 C, nothing frozen; user, 2026-12-11: "a rack is no cold store"). Read by F.earlyOutput.
    if state.dried <= before and not method.sausage then state.thawedStalled = (state.thawedStalled or 0) + thawed end
    noteFire()
    return state.dried > before
end

-- Done (or rotted) at the last look: from then it ages as food does.
local function finished(piece)
    return piece.state.cooked or F.pieceProgress(piece) >= 1
end

-- Brings every hanging piece up to now at place (Core's Rack.update).
function F.updateRack(rack, place, ledger, now, fire)
    Rack.update(rack, place, now, fire, ledger)
end

F.pieceIds = Rack.pieceIds
F.takePiece = Rack.take

-- A piece taken off before it is done (user, 2026-12-11, ROADMAP section 3): as it was hung, at the spoilage it took on
-- the rack and with its dryness kept. Its keeping loses what the hanging spoiled (its spoiling since it went up, and a
-- Corned piece's under-salting), as a finished piece's is; all of it gone, it comes off rotten. The hours it stood
-- without drying age it as raw food on a shelf in the same place (state.thawedStalled, F.rawAgeRate: frozen, it keeps; session 53 aged every stalled hour, and a stockfish half weeks up in the frost read
-- rotten). What it dried, its cold smoke and the rack's spoiling go in its modData
-- (HUNG_KEY), so hung again it goes on from there (newPiece); its tooltip reads "Dried 53%".
F.HUNG_KEY = "tpfmHung"
function F.earlyOutput(piece)
    local state = piece.state
    local item = F.itemFromKept(piece)
    item:setAge(item:getAge() + (state.thawedStalled or 0) / 24 * FluidAgeing.foodRotSpeed())
    local lost = math.max((state.spoiled or 0) - (piece.data.cureSpoiled or 0), 0)
    if piece.method == "meat" then lost = lost + F.underLoss(F.keptItem(piece), state) end
    if lost >= 1 then
        item:setAge(math.max(item:getAge(), item:getOffAgeMax()))
        item:getModData()[F.HUNG_KEY] = nil
        return item
    elseif lost > 0 then
        item:setAge(item:getAge() + item:getOffAge() * lost)
    end
    local modData = item:getModData()
    if (state.dried or 0) > 0 or (state.coldSmokeHours or 0) > 0 then
        modData[F.HUNG_KEY] = { method = piece.method, dried = state.dried or 0, smoke = state.coldSmokeHours,
            spoiled = state.spoiled or 0, lost = lost, thawed = state.thawedStalled, share = (F.pieceProgress(piece)) }
    else
        modData[F.HUNG_KEY] = nil
    end
    return item
end

-- A piece taken off part way and hung again (its HUNG_KEY): it goes on from its dryness, its cold smoke, the rack's
-- spoiling and its thawed stalled hours, which come out of its age again (earlyOutput put them in), so nothing counts
-- twice. Hung another way (a
-- salt fish in the Smokehouse's meat?) it starts afresh. Called by newPiece.
function F.resumeHung(piece, state, item)
    local hung = piece.data[F.HUNG_KEY]
    piece.data[F.HUNG_KEY] = nil
    if type(hung) ~= "table" or hung.method ~= piece.method then return end
    state.dried = hung.dried or 0
    state.spoiled = hung.spoiled or state.spoiled
    if hung.smoke and state.coldSmokeHours ~= nil then state.coldSmokeHours = hung.smoke end
    local back = (hung.lost or 0) * (item.getOffAge and item:getOffAge() or 0) + (hung.thawed or 0) / 24 * FluidAgeing.foodRotSpeed()
    if back > 0 then piece.age = math.max(0, piece.age - back) end
    state.thawedStalled = hung.thawed
end

-- A done piece ages on the rack at vanilla's pace from the hour it finished; dry cured meat left hanging where it
-- dried also ages on faster, as a finished stack did (F.ageHanging: its stamp moved back by the extra days).
local function addWaited(item, piece, now)
    local days = math.max((now or piece.doneHour) - piece.doneHour, 0) / 24
    item:setAge(item:getAge() + days * FluidAgeing.foodRotSpeed())
    if days > 0 and F.ageDays(item) then
        local modData = item:getModData()
        modData.agedFrom = (modData.agedFrom or 0) - days * (1 / F.HANG_AGE_SHARE - 1)
        F.rename(item)
    end
end

-- What a piece taken off gives, as the stack's OnCreate did (F.onCreateDried): rotten, what was hung, rotten; dry
-- cured meat in the shade, Dry Cured (air dried); otherwise the method's output with the piece's food, look and the
-- spoiling its stack took off its keeping, aged since it finished. A piece taken before it is done comes off as it
-- was hung, with what the hanging spoiled taken off its keeping (F.earlyOutput).
function F.rackOutput(piece, now)
    local state, source = piece.state, F.keptItem(piece)
    -- A link comes down smoked if its smoke was done before it went stale, else as it was, aged by its days hung.
    if METHODS[piece.method].sausage then
        return F.smokedLink(F.itemFromKept(piece), state, now or piece.lastLook, FluidAgeing.foodRotSpeed())
    end
    if not F.pieceDone(piece) then return F.earlyOutput(piece) end
    local item
    if F.stackRotten(state) then
        item = F.rottenStage(source, state)
    elseif state.cooked then
        -- Its cook done in the Smokehouse: Hot Smoked (pork as vanilla's Ham).
        item = F.smokedItem(source, state, F.HOT_FISH, F.HOT_MEAT)
    elseif F.inShed(state) and (F.coldDone(state) or state.smokeMeat) then
        -- Dried in the shed: with its hours of smoke Cold Smoked (meat Dry Cured, smoked); meat short of them air dried.
        item = F.smokedItem(source, state, F.COLD_FISH_OUT, F.DRY_CURED, not F.coldDone(state))
    elseif piece.method == "meat" and not F.inShed(state) and F.dryCuring(state) then
        -- Dry cured out of the shed: smoked if it had its hours of smoke there first (taken off and hung again, its
        -- smoke kept: F.resumeHung), as hams were cold smoked a few days and hung to finish in a cellar (user,
        -- 2026-12-26); air dried otherwise.
        item = F.smokedItem(source, state, F.COLD_FISH_OUT, F.DRY_CURED, not F.coldDone(state))
    elseif piece.method == "salt" and F.coldDone(state) then
        -- Salt fish dried out of the shed with all its hours of smoke had there first (kept as meat's): Cold Smoked
        -- (user, 2026-12-14); short of them, Salt Dried.
        item = F.smokedItem(source, state, F.COLD_FISH_OUT, F.DRY_CURED)
    else
        item = instanceItem(METHODS[piece.method].output)
        F.carry(source, item)
        local spoiled = state.spoiled or 0
        item:getModData().stackId, item:getModData().style = state.stackId, state.style
        item:setAge(spoiled >= 1 and item:getOffAgeMax() or item:getOffAge() * spoiled)
        if F.STAGES[item:getFullType()].matures then
            item:getModData().matureAge = item:getAge()
            F.rename(item)
        end
    end
    addWaited(item, piece, now)
    return item
end

-- The kind a done piece comes off as, for a menu icon only (F.rackOutput makes the real one: a leg's Country Ham,
-- pork's Ham and a rotted piece aren't told apart here). A link that went stale before its smoke comes off as it was.
function F.pieceOutputType(piece)
    local state, method = piece.state, METHODS[piece.method]
    if method.sausage then
        local smoked = state.smokedAt and not (state.staleAt and state.staleAt <= state.smokedAt)
        if not smoked then return piece.fullType end
        return method.sausage == "pork" and F.SMOKED_SAUSAGE or F.SMOKED_BLOOD_SAUSAGE
    end
    if state.cooked then return method.isMeat and F.HOT_MEAT or F.HOT_FISH end
    if F.inShed(state) then return method.isMeat and F.DRY_CURED or F.COLD_FISH_OUT end
    if method.isMeat and F.dryCuring(state) then return F.DRY_CURED end
    if piece.method == "salt" and F.coldDone(state) then return F.COLD_FISH_OUT end
    return method.output
end

-- What a spot shows (Core's Rack.spots shares the spots out by method, ROADMAP section 12, item 7): its pieces' look
-- at the least dry piece's stage, its first piece's style, rotten if any piece in it rotted; the spot's tile
-- (F.spotTile: 0 to SPOT_TILES - 1).
local function spotLook(pieces)
    local style, stage, rotten = pieces[1].state.style or F.STYLE_SALT, F.DRYING_STAGES - 1, false
    for _, piece in ipairs(pieces) do
        local progress, lost = F.pieceProgress(piece)
        rotten = rotten or lost
        if not F.pieceDone(piece) then stage = math.min(stage, F.dryingStage(progress)) end
    end
    return F.spotTile(style, stage, rotten)
end

-- A spot's tile on each rack, for F.spotTile's look: SPOT_TILES tiles a spot and face from the rack's first hanging
-- tile (spotSprite), numbered as spot_index in tools/build_tileset.py.
function F.hangingSprite(hanger, tile, slot, faceIndex)
    local tileHanger = Tiles.HANGERS[hanger.name]
    return tileHanger.spotSprite + (tile * hanger.stacks + slot - 1) * Tiles.FACE_COUNT + faceIndex
end

-- The tile each spot shows (nil for an empty spot), as Core shares them out.
function F.rackSpots(rack, hanger)
    return (Rack.spots(rack, hanger))
end

-- Engine side: the racks and the Smokehouse's record are Core's (Rack.lua).

F.isRack = Rack.isRack
F.rackOf = Rack.of
F.rackPlace = Rack.place
F.rackNow = Rack.now

-- This mod's pieces on Core's racks and in its Smokehouse.
Rack.kind({
    id = "fishmeat",
    owner = "FishMeat",
    takes = takes,
    refusal = itemRefusal,
    piece = newPiece,
    update = updatePiece,
    finished = finished,
    progress = function(piece) return F.pieceProgress(piece) end,
    output = function(piece, now) return F.rackOutput(piece, now) end,
    outputType = function(piece) return F.pieceOutputType(piece) end,
    group = function(piece) return piece.method end,
    spot = spotLook,
    sprite = function(hanger, look, slot, faceIndex) return F.spriteName(F.hangingSprite(hanger, look, slot, faceIndex)) end,
})
