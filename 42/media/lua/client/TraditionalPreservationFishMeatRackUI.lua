-- Traditional Preservation (Fish & Meat): what this mod's pieces show in TP Core's racks' menu and window (the racks
-- and the Smokehouse's hanging are Core's since 0.1.85: RackUI, its menu and Rack Info, TPRack the hand jobs). The
-- menu's Hang submenus a group (Salt Fish, Gutted Fish, Corned Meat, Country Cured Meat, Sausages) with a row for each
-- kind carried, and Rack Info on the settled look (all_info_mock): a band with the rack's state, the Station rows,
-- the load as cells (what is dragged onto them hangs) with the racks' lore, then one row a piece: its bar and text
-- from the stack status it always had (Info.batch on the piece's own state), what holds it back as its warning, its
-- process for the by-process sort, and a popup with its method, what it comes out as, the time left and any warning.
-- Smokehouse Info is the same window with the joined Stone Hearth's fire as its band (TP Core's SmokehouseUI.band),
-- the farm smokehouse's lore, and each piece's own smoke under its bar. Given to Core with RackUI.kind and words.
require "TraditionalPreservationFishMeatInfo"
local InfoWindow = require "TraditionalPreservationCore/InfoWindow"
local UI = require "TraditionalPreservationCore/UI"
local Smokehouse = require "TraditionalPreservationCore/Smokehouse"
local CoreRackUI = require "TraditionalPreservationCore/RackUI"
local KeepingTooltip = require "TraditionalPreservationCore/KeepingTooltip"
local FluidAgeing = require "TraditionalPreservationCore/FluidAgeing"
local ItemTooltip = require "TraditionalPreservationCore/ItemTooltip"
local F = TraditionalPreservationFishMeat
local Info = TraditionalPreservationFishMeatInfo

TraditionalPreservationFishMeatRackUI = TraditionalPreservationFishMeatRackUI or {}
local RackUI = TraditionalPreservationFishMeatRackUI

local KEY = "IGUI_TraditionalPreservationFishMeat_"
local DONE_COLOUR, ROTTEN_COLOUR = { 0.35, 0.7, 0.35 }, { 0.6, 0.3, 0.25 }
local METHOD_NAMES = { salt = KEY .. "MethodSalt", cold = KEY .. "MethodCold", meat = KEY .. "MethodCharque" }

-- An ArrayList of one, for F.stackOutcome.
local function listOf(item)
    return { size = function() return 1 end, get = function() return item end }
end

-- Each piece's icon, made once from its kept item (a weak table: a piece taken off lets it go).
local icons = setmetatable({}, { __mode = "k" })
local function iconOf(piece)
    local icon = icons[piece]
    if icon == nil then
        icon = F.itemFromKept(piece):getTexture() or false
        icons[piece] = icon
    end
    return icon or nil
end

-- A done piece's name and icon: what it comes off as (F.rackOutput's item: Dry Cured, Cold Smoked, Hot Smoked, a ham,
-- Aged; user, session 72: a Country Cured beef reads as the Dry Cured beef it has become). Made from the kept piece,
-- which it leaves as it is, at most once a game hour (the name ages with it); a weak table, as the icons.
local doneLooks = setmetatable({}, { __mode = "k" })
local function doneLook(piece, now)
    local hour = math.floor(now or piece.doneHour or 0)
    local known = doneLooks[piece]
    if not known or known.hour ~= hour then
        local item = F.rackOutput(piece, now)
        known = { hour = hour, name = item and string.gsub(item:getDisplayName(), "%s+$", "") or piece.name,
            icon = item and item:getTexture() or nil }
        doneLooks[piece] = known
    end
    return known
end

-- The icon of what the first done piece comes off as (Salt Dried, Stockfish, Charque ...), for Take Done; else
-- vanilla's crafted icon.
local CRAFTED_ICON = "media/ui/Entity/Icon_Crafted_48x48.png"
local function firstDoneIcon(rack)
    for _, piece in ipairs(rack.pieces or {}) do
        if F.pieceDone(piece) then
            local script = getScriptManager():FindItem(F.pieceOutputType(piece))
            if script then return script:getNormalTexture() end
        end
    end
    return CRAFTED_ICON
end

-- A link's popup: its smoking, what it comes down as, what the fire does for it, and when it goes stale.
local function drawSausagePopup(tooltip, piece, ledger, now)
    local status = F.sausageStatus(piece.state, ledger, now)
    UI.drawTooltip(tooltip, function(layout)
        UI.addLine(layout, KEY .. "Method", getText(status.hot and KEY .. "MethodSmokedSausage" or KEY .. "MethodSausage"))
        UI.addLine(layout, KEY .. "ComesOutAs", getItemNameFromFullType(F.pieceOutputType(piece)))
        if F.pieceDone(piece) then
            UI.addLine(layout, KEY .. "TimeLeft", getText(KEY .. "RackDone"))
        else
            UI.addLine(layout, KEY .. "InfoFire", getText(KEY .. "Sausage" .. status.fireEffect),
                status.fireEffect ~= (status.hot and "Cooking" or "Smoking") and UI.SLOW_COLOUR or nil)
        end
        if status.staleDays then
            UI.addLine(layout, KEY .. "Spoilage", UI.say(KEY .. (status.hot and "FreshSausageStaleIn" or "SausageStaleIn"),
                UI.keepTime(status.staleDays)), UI.WARNING_COLOUR)
        end
    end)
end

-- The popup: method, what it comes out as, time left (or why it stopped) and its warnings. The place and the
-- weather are the window's rows.
local function drawPopup(tooltip, piece, ledger, now)
    if F.RACK_METHODS[piece.method].sausage then return drawSausagePopup(tooltip, piece, ledger, now) end
    local state, method = piece.state, piece.method
    local isCold, isMeat = method == "cold", method == "meat"
    local status = isMeat and F.charqueStatus(state, ledger) or F.stackStatus(isCold, state, ledger)
    UI.drawTooltip(tooltip, function(layout)
        UI.addLine(layout, KEY .. "Method", getText(status.hotOnly and KEY .. "MethodHotOnly"
            or status.dryCuring and KEY .. "MethodDryCure" or METHOD_NAMES[method]))
        UI.addLine(layout, KEY .. "ComesOutAs", F.stackOutcome(state, listOf(F.keptItem(piece)), method))
        if F.pieceDone(piece) then
            UI.addLine(layout, KEY .. "TimeLeft", getText(KEY .. "RackDone"))
        elseif status.reason then
            UI.addLine(layout, KEY .. "TimeLeft", getText(KEY .. "Stopped" .. status.reason), UI.SLOW_COLOUR)
        else
            UI.addLine(layout, KEY .. "TimeLeft", status.hoursLeft and UI.timeText(status.hoursLeft, KEY .. "Time")
                or getText(KEY .. "Paused"))
        end
        local warning = F.spoilWarning(status, isCold)
        if warning then
            UI.addLine(layout, KEY .. "Spoilage", UI.say(warning, UI.percent(status.spoiled)), UI.WARNING_COLOUR)
        end
        if status.underSalted then
            UI.addLine(layout, KEY .. "UnderSalted", UI.say(status.hotOnly and KEY .. "UnderSaltedHotOnly" or KEY .. "UnderSaltedShed",
                string.format("%.0f", status.shedTemperature)), UI.WARNING_COLOUR)
        end
    end)
end

-- The Smokehouse's line under a piece's bar (panel C of art/rack_window_mock.png): its own smoke since it was hung.
-- A hot run counting (always for poultry, rabbit and Fresh Sausage), then its cold smoke against its need (with a
-- fire joined on a day over F.COLD_SMOKE_MAX, too warm to count), and a link's days to stale until it is smoked.
function RackUI.smokeNote(piece, now, ledger)
    local state, parts = piece.state, {}
    local function hours(key, have, need)
        table.insert(parts, UI.say(KEY .. key, string.format("%.1f", have or 0), string.format("%.0f", need)))
    end
    if F.RACK_METHODS[piece.method].sausage then
        local smoke, need = F.sausageSmoke(state)
        hours(state.sausage == "pork" and "HotSmokeHours" or "ColdSmokeNeed", smoke, need)
        if not state.smokedAt and state.staleAt and state.staleAt > now then
            table.insert(parts, UI.say(KEY .. "RackStaleIn", UI.keepTime((state.staleAt - now) / 24)))
        end
    else
        if state.hotSmokeHoursNeeded and not state.noHotSmoke and (state.hotOnly or F.cookShare(state)) then
            hours("HotSmokeHours", state.hotSmokeHours, state.hotSmokeHoursNeeded)
        end
        if not state.hotOnly and state.smokeNeed then
            hours("ColdSmokeNeed", state.coldSmokeHours, state.smokeNeed)
            if state.smokeFrom and ledger and (ledger.temperature or 0) > F.COLD_SMOKE_MAX then
                table.insert(parts, UI.say(KEY .. "RackTooWarm", tostring(F.COLD_SMOKE_MAX)))
            end
        end
    end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

-- Out of the Smokehouse, the smoke a dry curing piece or a salt fish brought with it (hung there first, taken off and
-- hung again: F.resumeHung), with what it comes off as by it (F.rackOutput: smoked once it has its hours; short of
-- them meat air dried, fish Salt Dried). Nil for a piece with no smoke, or one whose smoke changes nothing there
-- (charque).
function RackUI.carriedSmokeNote(piece)
    local state = piece.state
    local meat = piece.method == "meat" and F.dryCuring(state)
    if not (meat or piece.method == "salt") or F.inShed(state) or not state.smokeNeed
        or (state.coldSmokeHours or 0) <= 0 then
        return nil
    end
    local smoke = UI.say(KEY .. "ColdSmokeNeed", string.format("%.1f", state.coldSmokeHours), string.format("%.0f", state.smokeNeed))
    local short = meat and "RackComesAirDried" or "RackComesSaltDried"
    return UI.say(KEY .. "RackSmokeCarried", smoke, getText(KEY .. (F.coldDone(state) and "RackComesSmoked" or short)))
end

-- What holds a piece back, for its row's warning (amber, right) and the band: spoiling (the season, hot sun or too
-- little salt for the warmth) before stopped (its status's reason: rain, a shut room, too warm ...). Returns the
-- warning text, whether it is spoiling, and the reason it stopped, or nil. A done piece and a link have none.
-- A spoiling rate a day, from a share an hour: a decimal under 10%.
function RackUI.perDay(perHour)
    local percent = perHour * 2400
    return string.format(percent < 10 and "%.1f%%" or "%.0f%%", percent)
end

-- Why a piece is held back: its warning, whether it is spoiling, why it stopped; spoiling, its rate a share an hour
-- and the cap its harm stops at (F.spoilNow, through its status).
local function holdBack(piece, ledger)
    if F.pieceDone(piece) or F.RACK_METHODS[piece.method].sausage then return nil end
    local status = piece.method == "meat" and F.charqueStatus(piece.state, ledger)
        or F.stackStatus(piece.method == "cold", piece.state, ledger)
    if status.spoiling or status.scorching then
        local perHour = status.spoilPerHour or 0
        if perHour <= 0 then return UI.say(KEY .. "RackWarnSpoiling", UI.percent(status.spoiled)), true end
        return UI.say(KEY .. "RackWarnSpoilingRate", RackUI.perDay(perHour), UI.percent(status.spoiled)), true, nil,
            perHour, status.spoilCap
    end
    if status.underSalted then return getText(KEY .. "RackWarnUnderSalted"), true end
    if status.reason then return getText(KEY .. "RackWarn_" .. status.reason), false, status.reason end
    return nil
end

-- What the hover's item tooltip says about keeping for a piece still drying (TP Core's PieceList row.keepLines, mock
-- art/item_tooltip_wrap_mock.png panel C): the item it would come off as keeps its own clock only once off, so in
-- place of its "fresh for ... here" the piece's state as it hangs (spoiling, and why; under-salted; or not
-- spoiling), then how the item keeps if taken off now. A done piece and a link keep the item's own lines (nil).
local SPOIL_WHY = { Warm = "HangWhyWarm", TooWarm = "HangWhyWarm", Muggy = "HangWhyMuggy", Sun = "HangWhySun",
    Frost = "HangWhyFrost", Wet = "HangWhyWet" }
-- The temperature a reason names: unsalted fish's, meat's, hard frost's.
local SPOIL_AT = { Warm = F.RAW_SPOIL_ABOVE, TooWarm = F.HANG_WARM_ABOVE, Frost = F.HARD_FROST, Sun = F.HEAT_ABOVE }

function RackUI.hangingLines(piece, ledger, item)
    if F.pieceDone(piece) or F.RACK_METHODS[piece.method].sausage then return nil end
    local isCold = piece.method == "cold"
    local status = piece.method == "meat" and F.charqueStatus(piece.state, ledger) or F.stackStatus(isCold, piece.state, ledger)
    local spoiled = UI.percent(status.spoiled or 0)
    local lines = {}
    if status.underSalted then
        table.insert(lines, UI.say(KEY .. "HangUnderSalted", spoiled))
    elseif status.spoiling or status.scorching then
        local why = status.spoilWhy or "Warm"
        table.insert(lines, UI.say(KEY .. "HangSpoilingRate", spoiled, RackUI.perDay(status.spoilPerHour or 0),
            UI.say(KEY .. SPOIL_WHY[why], tostring(SPOIL_AT[why] or F.RAW_SPOIL_ABOVE))))
        if status.spoilCap then table.insert(lines, UI.say(KEY .. "HangSpoilCap", UI.percent(status.spoilCap))) end
        if isCold then table.insert(lines, getText(KEY .. "HangLessAsItDries")) end
    elseif (status.spoiled or 0) > 0 then
        table.insert(lines, UI.say(KEY .. "HangSpoiledSoFar", spoiled))
    else
        table.insert(lines, getText(KEY .. "HangNotSpoiling"))
    end
    -- Taken off now: the item's own clock from here, at vanilla's pace (Food Spoilage) where it would go.
    if item and instanceof(item, "Food") and not item:isRotten() then
        local rate = FluidAgeing.foodRotSpeed()
        local age, offAge, offAgeMax = item:getAge(), item:getOffAge(), item:getOffAgeMax()
        if rate > 0 and offAgeMax and offAgeMax < 1e8 then
            if age < offAge then
                table.insert(lines, UI.say(KEY .. "HangTakenOff", KeepingTooltip.days((offAge - age) / rate),
                    KeepingTooltip.days((offAgeMax - age) / rate)))
            else
                table.insert(lines, UI.say(KEY .. "HangTakenOffStale", KeepingTooltip.days((offAgeMax - age) / rate)))
            end
        end
    end
    return lines
end

-- One list row for a piece (TP Core's PieceList row). A done piece reads Done (or Rotten) and sorts first, named as it
-- comes off. Its tab
-- is its Hang group's (Salt Fish, Gutted Fish, Corned Meat, Country Cured Meat, Sausages), in the menu's order. In
-- the Smokehouse each row has its smoke under the bar; elsewhere a dry curing piece the smoke it brought. What holds it back is its warning (spoiling, or stopped: then
-- the bar reads its share alone, the warning says why).
function RackUI.pieceRow(piece, ledger, now)
    local batch = Info.batch(piece.method == "freshSausage" and "sausage" or piece.method, piece.state, ledger, now)
    local progress, rotten = F.pieceProgress(piece)
    local group = RackUI.pieceGroup(piece)
    local row = { name = piece.name, tab = getText(KEY .. "RackTab_" .. group), tabOrder = RackUI.GROUP_ORDER[group],
        share = progress, text = batch.progressText,
        colour = batch.slow and Info.SLOW_COLOUR or Info.GOOD_COLOUR, weather = batch.weather,
        note = F.inShed(piece.state) and RackUI.smokeNote(piece, now, ledger) or RackUI.carriedSmokeNote(piece),
        popup = function(tooltip) drawPopup(tooltip, piece, ledger, now) end,
        keepLines = function(item) return RackUI.hangingLines(piece, ledger, item) end }
    row.warning, row.spoiling, row.stopped, row.spoilPerHour, row.spoilCap = holdBack(piece, ledger)
    if row.stopped then row.text = UI.percent(progress) end
    if rotten then
        row.text, row.colour, row.spoiling = getText(KEY .. "OutcomeRotten"), ROTTEN_COLOUR, true
    elseif F.pieceDone(piece) then
        row.text, row.colour, row.weather = getText(KEY .. "RackDone"), DONE_COLOUR, nil
    end
    if F.pieceDone(piece) then row.name = doneLook(piece, now).name end
    return row
end

-- Everything Rack Info shows: { rows (label key, value), pieces (list rows), notes }. hanger is the rack's
-- (F.hangerOf), place where it stands; fire the Smokehouse's (Info.fireWord), nil for a rack.
function RackUI.view(rack, hanger, place, ledger, now, fire)
    local limits = F.RACK_LIMITS[hanger.name]
    local holds = UI.say(KEY .. "RackHolds", tostring(F.rackCount(rack)), tostring(limits.pieces),
        string.format("%.1f", F.rackWeight(rack)), tostring(limits.total), tostring(limits.heaviest))
    local pieces, notes, weather, done = {}, {}, false, 0
    for _, piece in ipairs(rack.pieces or {}) do
        local row = RackUI.pieceRow(piece, ledger, now)
        row.icon = F.pieceDone(piece) and doneLook(piece, now).icon or iconOf(piece)
        row.pieceId = piece.id
        table.insert(pieces, row)
        weather = weather or row.weather == true
        if F.pieceDone(piece) then done = done + 1 end
    end
    if done > 0 then table.insert(notes, UI.say(KEY .. "RackDoneNote", tostring(done))) end
    if weather then table.insert(notes, getText(KEY .. "InfoWeather")) end
    if #pieces == 0 then table.insert(notes, getText(KEY .. "InfoEmpty")) end
    -- The Smokehouse warmed by its joined Stone Hearth: the shed's temperature and the fire in the Place row's bracket.
    local temperature, placeNote = F.ownTemperature(ledger, place), nil
    if place == Smokehouse.PLACE then
        temperature = Smokehouse.temperature(ledger, fire)
        if Smokehouse.lift(fire) > 0 then placeNote = getText("IGUI_TraditionalPreservationCore_SmokehouseFire_" .. fire) end
    end
    return { rows = Info.placeRows(place, ledger, holds, fire), pieces = pieces, notes = notes,
        doneIds = F.pieceIds(rack, true), allIds = F.pieceIds(rack), waitText = RackUI.waitText(rack, ledger),
        place = place, temperature = temperature, placeNote = placeNote,
        stationRows = RackUI.stationRows(hanger, place, ledger),
        holding = RackUI.holding(rack, hanger), band = { RackUI.band(pieces, place, ledger) } }
end

-- Rack Info's own Station rows under Place and Season (TP Core's stationBlock; label key, value): the wind where it
-- reaches, the wetness in the open, and the heaviest piece the rack takes.
function RackUI.stationRows(hanger, place, ledger)
    local rows = {}
    if place == "Open" or place == "Covered" or place == "AiredRoom" then
        table.insert(rows, { KEY .. "Wind", getText(F.windWord(ledger.wind)) })
    end
    if place == "Open" then table.insert(rows, { KEY .. "InfoWetness", UI.percent(ledger.wetness or 0) }) end
    table.insert(rows, { KEY .. "RackPieces", UI.say(KEY .. "RackPiecesValue", tostring(F.RACK_LIMITS[hanger.name].heaviest)) })
    return rows
end

-- The band (all_info_mock), the worst first: empty; a piece spoiling or rotted (with the fastest rate a day, and the
-- cap a capped harm stops at); all done; a piece stopped (the first one's reason); else drying, with the wind where it
-- reaches. pieces are the view's rows. Returns the word's key, the finished text and the colours.
function RackUI.band(pieces, place, ledger)
    local count, done, spoiling, stopped, reason = #pieces, 0, 0, 0, nil
    local fastest, cap = 0, nil
    for _, row in ipairs(pieces) do
        if row.spoiling then spoiling = spoiling + 1 end
        if row.spoiling and (row.spoilPerHour or 0) > fastest then fastest = row.spoilPerHour end
        if row.spoiling and row.spoilCap then cap = row.spoilCap end
        if row.stopped then stopped, reason = stopped + 1, reason or row.stopped end
        if row.colour == DONE_COLOUR then done = done + 1 end
    end
    if count == 0 then return KEY .. "RackBandEmpty", getText(KEY .. "RackBandEmptyText"), InfoWindow.BAND_IDLE end
    if spoiling > 0 then
        local text = UI.say(KEY .. "RackBandSpoilingText", tostring(spoiling), tostring(count))
        if fastest > 0 then
            text = cap and UI.say(KEY .. "RackBandSpoilingCapText", tostring(spoiling), tostring(count), RackUI.perDay(fastest), UI.percent(cap))
                or UI.say(KEY .. "RackBandSpoilingRateText", tostring(spoiling), tostring(count), RackUI.perDay(fastest))
        end
        return KEY .. "TubBandSpoiling", text, InfoWindow.BAND_AT_RISK
    end
    if done == count then return KEY .. "RackDone", UI.say(KEY .. "RackBandDoneText", tostring(done)), InfoWindow.BAND_WORKING end
    if stopped > 0 then
        return KEY .. "RackBandStopped", UI.say(KEY .. "RackBandStoppedText", getText(KEY .. "RackBandWhy_" .. reason),
            tostring(stopped), tostring(count)), InfoWindow.BAND_WAITING
    end
    if place == "Open" or place == "Covered" or place == "AiredRoom" then
        local wind = string.gsub(F.windWord(ledger.wind), "^.*_Wind", "")
        return KEY .. "RackBandDrying", UI.say(KEY .. "RackBandDryingWindText", getText(KEY .. "RackBandWind_" .. wind),
            tostring(done), tostring(count)), InfoWindow.BAND_WORKING
    end
    return KEY .. "RackBandDrying", UI.say(KEY .. "RackBandDryingText", tostring(done), tostring(count)), InfoWindow.BAND_WORKING
end

-- The load's cells (tools/cell_patterns.py in TP Core): fish, meat and links each in their pattern, by weight.
local LOAD_COLOUR = { 0.59, 0.51, 0.39 }
local PATTERNS = { salt = "media/textures/TPCell_Fish.png", cold = "media/textures/TPCell_Fish.png",
    meat = "media/textures/TPCell_Meat.png", sausage = "media/textures/TPCell_Sausage.png",
    freshSausage = "media/textures/TPCell_Sausage.png" }
RackUI.PATTERNS = PATTERNS

-- The share of the rack taken: by weight or by count, whichever is fuller.
local function loadShare(limits, count, weight)
    return math.max(count / limits.pieces, weight / limits.total)
end

-- The load as Holds' cells: its weight against the rack's, its pieces against its count, in parts by pattern.
function RackUI.holding(rack, hanger)
    local limits = F.RACK_LIMITS[hanger.name]
    local count, weight = F.rackCount(rack), F.rackWeight(rack)
    local byPattern, parts = {}, {}
    for _, piece in ipairs(rack.pieces or {}) do
        local pattern = PATTERNS[piece.method]
        if not byPattern[pattern] then
            byPattern[pattern] = { pattern = pattern, weight = 0 }
            table.insert(parts, byPattern[pattern])
        end
        byPattern[pattern].weight = byPattern[pattern].weight + piece.weight
    end
    return { kind = "cells", name = getText(KEY .. "RackLoad"),
        amount = UI.say(KEY .. "RackLoadWeight", string.format("%.1f", weight), tostring(limits.total)),
        state = UI.say(KEY .. "RackLoadPieces", tostring(count), tostring(limits.pieces)),
        share = loadShare(limits, count, weight), colour = LOAD_COLOUR, parts = #parts > 0 and parts or nil }
end

-- Why Take Done is greyed: nothing hangs, or when the next piece will be done (or that nothing dries now).
function RackUI.waitText(rack, ledger)
    if F.rackCount(rack) == 0 then return getText(KEY .. "RackNothingHanging") end
    local soonest = RackUI.soonestHours(rack, ledger)
    return soonest and UI.say(KEY .. "RackNoneFinished", UI.durationText(soonest)) or getText(KEY .. "RackNoneFinishedStopped")
end

-- The Smokehouse's fire word (Info.fireWord), nil for a rack.
local function fireOf(station)
    return Smokehouse.isChamber(station) and Info.fireWord(station) or nil
end

-- The notes under a rack's window: done pieces keep, times assume the weather, and how to hang.
local function rackNotes(rackView, chamber)
    local notes = {}
    for _, note in ipairs(rackView.notes) do
        if note ~= getText(KEY .. "InfoEmpty") then table.insert(notes, note) end
    end
    table.insert(notes, getText(KEY .. (chamber and "SmokehouseNoteDrag" or "RackNoteDrag")))
    return notes
end

-- The rack (brought up to now at its place by Core) and what the window shows: the view, with Take Done's icon, the
-- Smokehouse's cool-day check and the window's notes.
local function windowView(station, rack, place)
    local rackView = RackUI.view(rack, F.hangerOf(station), place, F.getLedger(), getGameTime():getWorldAgeHours(), fireOf(station))
    rackView.doneIcon = firstDoneIcon(rack)
    -- Cold smoke counts only on a cool day (F.COLD_SMOKE_MAX): the Smokehouse's band says when it doesn't.
    rackView.tooWarm = (F.getLedger().temperature or 0) > F.COLD_SMOKE_MAX
    rackView.notes = rackNotes(rackView, Smokehouse.isChamber(station))
    return rackView
end

-- Opens Rack Info or Smokehouse Info (TP Core's); what the menu and window serve, Core's.
RackUI.open = CoreRackUI.open
RackUI.isRack = F.isRack
RackUI.isHanger = CoreRackUI.isHanger
RackUI.hang = CoreRackUI.hang
RackUI.take = CoreRackUI.take

-- The menu

-- A refusal as the menu says it: too heavy names the piece's weight and every rack's limit.
function RackUI.refusalText(refusal, hanger, item)
    if refusal ~= F.REFUSALS.tooHeavy then return getText(refusal) end
    local limits = F.RACK_LIMITS
    if hanger.closed then
        return UI.say(KEY .. "RackTooHeavyChamber", string.format("%.1f", item:getActualWeight()), tostring(limits.chamber.heaviest))
    end
    return UI.say(KEY .. "RackTooHeavy", getText(KEY .. "RackWord_" .. hanger.name), string.format("%.1f", item:getActualWeight()),
        tostring(limits.frame.heaviest), tostring(limits.medium.heaviest), tostring(limits.large.heaviest))
end

-- A Hang row for each kind carried (by name, in name order; labelled with the name, under its group's submenu), as
-- Core's PiecesUI.row takes it: the pieces that would
-- go on, lightest first so the most fit, and how many fit now; a kind none of whose pieces this rack takes is refused
-- with the first one's reason. items are the carried pieces of any kind the racks hang.
function RackUI.hangRows(rack, hanger, place, items)
    local kinds, names = {}, {}
    for _, item in ipairs(items) do
        local name = UI.itemName(item)
        if not kinds[name] then
            kinds[name] = {}
            table.insert(names, name)
        end
        table.insert(kinds[name], item)
    end
    table.sort(names)
    local limits = F.RACK_LIMITS[hanger.name]
    local count, weight = F.rackCount(rack), F.rackWeight(rack)
    local rows = {}
    for _, name in ipairs(names) do
        local takes, refusal, carriedWeight = {}, nil, 0
        for _, item in ipairs(kinds[name]) do
            carriedWeight = carriedWeight + item:getActualWeight()
            local why = F.rackRefusal({}, hanger, place, item)
            if why then
                refusal = refusal or RackUI.refusalText(why, hanger, item)
            else
                table.insert(takes, item)
            end
        end
        table.sort(takes, function(a, b) return a:getActualWeight() < b:getActualWeight() end)
        local fits, fitWeight = {}, weight
        for _, item in ipairs(takes) do
            if count + #fits >= limits.pieces or fitWeight + item:getActualWeight() > limits.total then break end
            table.insert(fits, item)
            fitWeight = fitWeight + item:getActualWeight()
        end
        local row = { label = name, icon = kinds[name][1]:getTexture(),
            pieces = #fits > 0 and fits or takes, room = #fits, refusal = #takes == 0 and refusal or nil,
            noRoom = getText(KEY .. "RackFull") }
        row.help = table.concat({
            UI.say(KEY .. "RackHangCarried", tostring(#kinds[name]), name, string.format("%.1f", carriedWeight)),
            UI.say(KEY .. "RackHangFits", tostring(#fits), string.format("%.1f", limits.total - weight)),
            getText(KEY .. "RackHangClock") }, " <LINE> ")
        table.insert(rows, row)
    end
    return rows
end

-- The menu's Hang groups, in menu order: what a piece is decides its group (a meat's cure, Corned or Country Cured).
RackUI.GROUPS = { "salt", "cold", "corned", "country", "sausage" }
local METHOD_GROUPS = { salt = "salt", cold = "cold", sausage = "sausage", freshSausage = "sausage" }

local function groupFor(method, longCure)
    if method == "meat" then return longCure and "country" or "corned" end
    return METHOD_GROUPS[method]
end

function RackUI.groupOf(item)
    return groupFor(F.hangMethod(item:getFullType()), item:getModData().longCure)
end

-- A hanging piece's group, as its item's was: Rack Info's tab for it (TP Core's PieceList).
function RackUI.pieceGroup(piece)
    return groupFor(piece.method, piece.data and piece.data.longCure)
end
-- Each group's place in the menu, for the tabs' order.
RackUI.GROUP_ORDER = {}
for index, group in ipairs(RackUI.GROUPS) do RackUI.GROUP_ORDER[group] = index end

-- The Hang groups that have something carried: { group, label, rows (RackUI.hangRows of its pieces), refusal (the
-- first row's reason when no row is open) }.
function RackUI.hangGroups(rack, hanger, place, items)
    local byGroup = {}
    for _, item in ipairs(items) do
        local group = RackUI.groupOf(item)
        byGroup[group] = byGroup[group] or {}
        table.insert(byGroup[group], item)
    end
    local groups = {}
    for _, group in ipairs(RackUI.GROUPS) do
        if byGroup[group] then
            local rows, refusal, open = RackUI.hangRows(rack, hanger, place, byGroup[group]), nil, false
            for _, row in ipairs(rows) do
                if row.refusal then refusal = refusal or row.refusal else open = true end
            end
            table.insert(groups, { group = group, label = getText("ContextMenu_TraditionalPreservationFishMeat_RackHang_" .. group),
                rows = rows, refusal = not open and refusal or nil })
        end
    end
    return groups
end

-- The soonest hours left of any piece still hanging, or nil (none, or every one stopped). A link's smoke has no
-- hours left to tell: it waits on the fire.
function RackUI.soonestHours(rack, ledger)
    local soonest
    for _, piece in ipairs(rack.pieces or {}) do
        if not F.pieceDone(piece) and not F.RACK_METHODS[piece.method].sausage then
            local status = piece.method == "meat" and F.charqueStatus(piece.state, ledger)
                or F.stackStatus(piece.method == "cold", piece.state, ledger)
            if status.hoursLeft and (not soonest or status.hoursLeft < soonest) then soonest = status.hoursLeft end
        end
    end
    return soonest
end

-- What Rack Info makes of a selection dragged onto its cells (TP Core's DropZone judge): the pieces it would hang,
-- lightest first so the most fit, by the menu's rules; the lines to show; why the rest won't hang; and the cells
-- they would fill, in the first one's pattern.
function RackUI.dropJudge(rack, hanger, place, items)
    local limits = F.RACK_LIMITS[hanger.name]
    local count, weight = F.rackCount(rack), F.rackWeight(rack)
    local takes, refused = {}, nil
    for _, item in ipairs(items) do
        local why = F.rackRefusal({}, hanger, place, item)
        if why then refused = refused or RackUI.refusalText(why, hanger, item) else table.insert(takes, item) end
    end
    table.sort(takes, function(a, b) return a:getActualWeight() < b:getActualWeight() end)
    local take, takeWeight = {}, weight
    for _, item in ipairs(takes) do
        if count + #take >= limits.pieces or takeWeight + item:getActualWeight() > limits.total then
            refused = refused or getText(KEY .. "RackFull")
            break
        end
        table.insert(take, item)
        takeWeight = takeWeight + item:getActualWeight()
    end
    if #take == 0 then return { take = take, lines = { refused or getText(KEY .. "RackFull") }, refused = refused, cells = 0 } end
    local lines = { UI.say(KEY .. "RackDropHang", tostring(#take), tostring(#items)),
        UI.say(KEY .. "RackDropRoom", string.format("%.1f", limits.total - weight)) }
    if #take < #items then table.insert(lines, getText(KEY .. "RackDropSome")) end
    local Holds = require "TraditionalPreservationCore/Holds"
    local cells = Holds.filledCells({ share = loadShare(limits, count + #take, takeWeight) })
        - Holds.filledCells({ share = loadShare(limits, count, weight) })
    return { take = take, lines = lines, refused = #take < #items and refused or nil, cells = cells,
        pattern = PATTERNS[F.hangMethod(take[1]:getFullType())] }
end

-- Every carried piece of a kind some rack hangs (the rest of the rules are the rack's to say).
local function hangable(item)
    return instanceof(item, "Food") and F.fishRefusal(item:getFullType()) == nil
end

-- The Smokehouse's fire for the menu's status row: its place, then the joined Stone Hearth's fire.
local function placeText(station, place)
    local fire = fireOf(station)
    return fire and UI.placeName(place) .. " <LINE> " .. getText(KEY .. "InfoFire") .. ": "
        .. getText(KEY .. "InfoFire" .. string.upper(string.sub(fire, 1, 1)) .. string.sub(fire, 2)) or UI.placeName(place)
end

-- This mod's pieces in TP Core's racks' menu and window.
CoreRackUI.kind("fishmeat", {
    view = windowView,
    hangGroups = function(rack, hanger, place, playerObj)
        return RackUI.hangGroups(rack, hanger, place, UI.findItems(playerObj, hangable))
    end,
    dropJudge = RackUI.dropJudge,
    waitText = function(rack) return RackUI.waitText(rack, F.getLedger()) end,
    placeText = placeText,
})
CoreRackUI.words({
    holds = KEY .. "RackMenuHolds", takeDone = "ContextMenu_TraditionalPreservationFishMeat_RackTakeDone",
    takeAll = "ContextMenu_TraditionalPreservationFishMeat_RackTakeAll",
    takeAllCount = "ContextMenu_TraditionalPreservationFishMeat_RackTakeAllCount", takeAllHelp = KEY .. "RackTakeAllHelp",
    hanging = KEY .. "RackHanging", listCount = KEY .. "RackListCount", lore = KEY .. "RackLore",
    chamberLore = KEY .. "SmokehouseLore", widthPrefix = "TraditionalPreservationFishMeat.",
})

-- A piece taken off a rack part way says how far it dried (F.earlyOutput's HUNG_KEY): hung again it goes on from there.
function RackUI.driedLine(item)
    local hung = item and item:getModData()[F.HUNG_KEY]
    if type(hung) ~= "table" or not hung.share then return nil end
    return UI.say(KEY .. "DriedSoFar", UI.percent(hung.share))
end
ItemTooltip.add(RackUI.driedLine)
