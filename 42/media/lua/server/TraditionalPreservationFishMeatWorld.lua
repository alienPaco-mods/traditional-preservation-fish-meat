-- Traditional Preservation (Fish & Meat): keeps the weather totals, brings the pieces on each rack (Drying Frame,
-- Hanging Beam, Gantry) and in each Smokehouse up to now, and shows what is on each rack (TP Core's World tracks the
-- Salting Tub). SpriteOverlayConfig can't show one sprite per fish, so this reads each station and layers sprites itself.
if isClient() then return end

TraditionalPreservationFishMeatWorld = TraditionalPreservationFishMeatWorld or {}
local Station = require "TraditionalPreservationCore/Station"
local Weather = require "TraditionalPreservationCore/Weather"
local Smokehouse = require "TraditionalPreservationCore/Smokehouse"
local Tiles = require "TraditionalPreservationFishMeat/Tiles"
local CoreTiles = require "TraditionalPreservationCore/Tiles"
local F = TraditionalPreservationFishMeat

local FACE_COUNT = Tiles.FACE_COUNT

local function showSprites(station, sessionState, signature, sprites)
    local names = {}
    for slot, index in ipairs(sprites) do names[slot] = F.spriteName(index) end
    Station.showSprites(station, sessionState, signature, names)
end

-- A spot's tile (F.spotTile) on a rack, numbered as spot_index in tools/build_tileset.py.
function TraditionalPreservationFishMeatWorld.hangingSprite(hanger, tile, slot, faceIndex)
    return hanger.spotSprite + (tile * hanger.stacks + slot - 1) * FACE_COUNT + faceIndex
end

-- A rack: its pieces brought up to now at its place, each spot drawn by F.rackSpots (empty spots draw nothing).
local function refreshRack(station, sessionState)
    local hanger = sessionState.hanger
    local looks = F.rackSpots(F.rackNow(station), hanger)
    local sprites, signature = {}, {}
    for slot = 1, hanger.stacks do
        local look = looks[slot]
        signature[slot] = tostring(look)
        if look then table.insert(sprites, TraditionalPreservationFishMeatWorld.hangingSprite(hanger, look, slot, sessionState.faceIndex)) end
    end
    showSprites(station, sessionState, table.concat(signature, ","), sprites)
end

-- TP Core's Smokehouse: its pieces brought up to now (F.rackNow: its place and the joined Stone Hearth's fire) on the
-- back left tile, the one that keeps the record (Smokehouse.recordTile), so the shed steps once. It is closed: Core
-- draws its look, the door's finished pieces from this mod's count (Smokehouse.countsFinished).
local function refreshChamber(station)
    local _, part, col = Smokehouse.tileOf(station)
    if part == 0 and col == 0 then F.rackNow(station) end
end

local function refresh(station, sessionState)
    if sessionState.chamber then return refreshChamber(station) end
    return refreshRack(station, sessionState)
end

local function newSessionState(station)
    if Smokehouse.isChamber(station) then return { chamber = true } end
    local index = F.stationIndex(station)
    if not index then return nil end

    return { rack = true, hanger = F.hangerFor(index), faceIndex = index % FACE_COUNT }
end

local sprites = {}
for _, name in ipairs(Tiles.STATIONS) do table.insert(sprites, name) end
for _, name in ipairs(CoreTiles.CHAMBERS) do table.insert(sprites, name) end

local tracker = Station.tracker({ sprites = sprites, newSessionState = newSessionState, refresh = refresh })

TraditionalPreservationFishMeatWorld.track = tracker.track

-- Redraws a tracked station now, without waiting for the next tick, e.g. after a player hangs a piece. One built this
-- session is tracked from here on: it hasn't been through the map loader.
function TraditionalPreservationFishMeatWorld.refresh(station)
    local sessionState = F.isStation(station) and tracker.track(station) or tracker.sessionStateOf(station)
    if sessionState then refresh(station, sessionState) end
end

Weather.onReading(function(now, climate)
    F.advance(F.getLedger(), now, {
        temperature = climate:getTemperature(),
        humidity = climate:getHumidity(),
        precipitation = climate:getPrecipitationIntensity(),
        isSnow = climate:getPrecipitationIsSnow(),
        wind = climate:getWindIntensity(),
    })
    F.recordPotted(now, climate:getTemperature())
    F.recordBlood(now, climate:getTemperature())
end)


tracker.start()
