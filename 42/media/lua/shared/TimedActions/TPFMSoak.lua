-- Traditional Preservation (Fish & Meat): Soak at Sink, soaking one salt dried fish, stockfish or charque with
-- SOAK_LITRES from a sink, bathtub, barrel or well of clean water. With carried water it is the Soak recipe.
require "TimedActions/ISBaseTimedAction"
require "TraditionalPreservationFishMeat"

TPFMSoak = ISBaseTimedAction:derive("TPFMSoak")

local F = TraditionalPreservationFishMeat
local Action = require "TraditionalPreservationCore/Action"

local function hasWater(self)
    return self.source:getSquare() ~= nil and not self.source:isTaintedWater() and self.source:getFluidAmount() >= F.SOAK_LITRES
end

function TPFMSoak:isValid()
    return self.character:getInventory():containsRecursive(self.piece) and F.canSoak(self.piece) and hasWater(self)
end

function TPFMSoak:waitToStart()
    self.character:faceThisObject(self.source)
    return self.character:shouldBeTurning()
end

function TPFMSoak:start()
    self:setActionAnim("ScrubClothWithSoap")
    self:setOverrideHandModels(nil, nil)
end

function TPFMSoak:complete()
    if not hasWater(self) or not F.canSoak(self.piece) then return false end
    self.source:useFluid(F.SOAK_LITRES)
    local soaked = F.soakFrom(self.piece)
    Action.removeItem(self.piece)
    self.character:getInventory():AddItem(soaked)
    return true
end

function TPFMSoak:perform()
    ISBaseTimedAction.perform(self)
end

function TPFMSoak:getDuration()
    return Action.duration(self.character, F.SOAK_TICKS)
end

function TPFMSoak:new(character, piece, source)
    local o = ISBaseTimedAction.new(self, character)
    o.piece = piece
    o.source = source
    o.maxTime = o:getDuration()
    return o
end
