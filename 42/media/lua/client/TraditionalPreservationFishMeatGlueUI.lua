-- Traditional Preservation (Fish & Meat): glue liquor in the cauldron of TP Core's Stone Hearth. Put in for Glue on the
-- Stone Hearth's menu has a row for bone pieces and one for fish heads carried: all the water's worth at once (the
-- pots' ratio), refused with the count when there are too few or the cauldron holds anything but water. Stone Hearth
-- Info says how the liquor is doing.
require "TraditionalPreservationFishMeatGlue"
local UI = require "TraditionalPreservationCore/UI"
local CauldronFluid = require "TraditionalPreservationCore/CauldronFluid"
local CauldronUI = require "TraditionalPreservationCore/CauldronUI"
local Cauldron = require "TraditionalPreservationCore/Cauldron"
local Fire = require "TraditionalPreservationCore/Fire"
local PiecesUI = require "TraditionalPreservationCore/PiecesUI"
local F = TraditionalPreservationFishMeat

local KEY = "IGUI_TraditionalPreservationFishMeat_"
local MENU_KEY = "ContextMenu_TraditionalPreservationFishMeat_"

-- Where the makings go: the fire's cauldron, brought up to the minute (TP Core's Cauldron.of), all or none.
local function glueInto(fire, glue)
    return {
        station = fire,
        here = function() return fire:getSquare() ~= nil end,
        room = function() return F.glueMakingsNeeded(Cauldron.cauldronModData(fire:getModData()), glue) or 0 end,
        put = function(_, hoursLeft, now) return F.putGlueMakings(Cauldron.of(fire), glue, hoursLeft, now) end,
        after = function() Fire.redraw(fire) end,
    }
end

CauldronUI.addMenu(function(menu, playerObj, fire, cauldron)
    for _, glue in ipairs(F.CAULDRON_GLUES) do
        local found = playerObj:getInventory():getAllEvalRecurse(function(item) return F.glueMaking(item, glue) end)
        local pieces = {}
        for i = 0, found:size() - 1 do table.insert(pieces, found:get(i)) end
        if #pieces > 0 then
            pieces = PiecesUI.oldestFirst(pieces, F.glueMakingHoursLeft)
            local needed = F.glueMakingsNeeded(cauldron, glue)
            local option = menu:addOption(UI.say(MENU_KEY .. "GlueInCauldron_" .. glue.name, tostring(#pieces)), nil, function()
                local chosen = {}
                for index = 1, needed do chosen[index] = pieces[index] end
                PiecesUI.queue(playerObj, glueInto(fire, glue), { hoursLeft = F.glueMakingHoursLeft }, chosen,
                    function() return luautils.walkAdj(playerObj, fire:getSquare(), true) end)
            end)
            option.itemForTexture = pieces[1]
            if not needed then
                UI.refuse(option, getText(KEY .. "GlueNeedsWater"))
            elseif #pieces < needed then
                UI.refuse(option, UI.say(KEY .. "GlueTooFew_" .. glue.name, tostring(needed),
                    string.format("%.1f", (cauldron.ml or 0) / 1000), tostring(#pieces)))
            else
                UI.tooltip(option, UI.say(KEY .. "GlueHelp_" .. glue.name, tostring(needed),
                    string.format("%.1f", (cauldron.ml or 0) / 1000)))
            end
        end
    end
end)

CauldronUI.addNotes(function(fireView, notes)
    local cauldron = fireView.part
    if (cauldron.ml or 0) <= 0 then return end
    if cauldron.fluid == F.SPOILED_GLUE_LIQUOR then
        table.insert(notes, getText(KEY .. "GlueSpoiled"))
        return
    end
    local now = getGameTime():getWorldAgeHours()
    local offIn = UI.hoursText(math.max((cauldron.offAt or now) - now, 0))
    for _, glue in ipairs(F.CAULDRON_GLUES) do
        if cauldron.fluid == glue.raw then
            table.insert(notes, UI.say(KEY .. "GlueSimmering", UI.hoursText(CauldronFluid.hoursToTurn(cauldron) or 0), offIn))
        elseif cauldron.fluid == glue.liquor then
            table.insert(notes, UI.say(KEY .. "GlueReady_" .. glue.name, offIn))
        end
    end
end)
