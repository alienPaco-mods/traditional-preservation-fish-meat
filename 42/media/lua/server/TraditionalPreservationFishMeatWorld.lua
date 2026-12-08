-- Traditional Preservation (Fish & Meat): keeps the weather totals. The racks (Drying Frame, Hanging Beam, Gantry) and
-- the Smokehouse's pieces are brought up to now and drawn by TP Core's RackWorld since 0.1.85 (this mod's hanging tiles
-- through its kind's sprite, F.hangingSprite); the Salting Tub by TP Core's SaltingTubWorld. The names below pass on.
if isClient() then return end

TraditionalPreservationFishMeatWorld = TraditionalPreservationFishMeatWorld or {}
local Weather = require "TraditionalPreservationCore/Weather"
require "TraditionalPreservationCore/RackWorld"
local F = TraditionalPreservationFishMeat
local RackWorld = TraditionalPreservationCoreRack

TraditionalPreservationFishMeatWorld.hangingSprite = F.hangingSprite
TraditionalPreservationFishMeatWorld.track = RackWorld.track
TraditionalPreservationFishMeatWorld.refresh = RackWorld.refresh

Weather.onReading(function(now, climate)
    F.advance(F.getLedger(), now, {
        temperature = climate:getTemperature(),
        humidity = climate:getHumidity(),
        precipitation = climate:getPrecipitationIntensity(),
        isSnow = climate:getPrecipitationIsSnow(),
        wind = climate:getWindIntensity(),
    })
    F.recordPotted(now, climate:getTemperature())
    F.recordKept(now, climate:getTemperature())
    F.recordBlood(now, climate:getTemperature())
end)
