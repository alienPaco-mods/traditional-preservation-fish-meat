-- Traditional Preservation (Fish & Meat): Scoop Out a Portion, a Potted Meat portion of about 500 kcal out of a Crock
-- of Potted Meat, as stale or rotten as the crock; the last scoop gives the vessel back (F.scoopPotted).
require "TimedActions/ISBaseTimedAction"
require "TraditionalPreservationFishMeat"

TPFMScoopPotted = ISBaseTimedAction:derive("TPFMScoopPotted")

local F = TraditionalPreservationFishMeat
local Action = require "TraditionalPreservationCore/Action"
local DURATION = 30

function TPFMScoopPotted:isValid()
    return self.character:getInventory():containsRecursive(self.crock) and F.crockPortions(self.crock) >= F.POTTED_EMPTY
end

function TPFMScoopPotted:start()
    self:setActionAnim("Loot")
end

function TPFMScoopPotted:complete()
    F.scoopPotted(self.character, self.crock)
    return true
end

function TPFMScoopPotted:perform()
    ISBaseTimedAction.perform(self)
end

function TPFMScoopPotted:getDuration()
    return Action.duration(self.character, DURATION)
end

function TPFMScoopPotted:new(character, crock)
    local o = ISBaseTimedAction.new(self, character)
    o.crock = crock
    o.maxTime = o:getDuration()
    return o
end
