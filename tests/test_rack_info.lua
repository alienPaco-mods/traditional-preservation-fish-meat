-- Checks Rack Info's view outside the game (TraditionalPreservationFishMeatRackUI.lua): the place rows and what the
-- rack holds, a list row for each piece with its process, done and rotten pieces, the notes, and the popup's lines.
-- Run from the mod folder: luajit tests/test_rack_info.lua
local H = dofile((os.getenv("TPCORE") or "../TraditionalPreservationCore") .. "/tests/harness.lua")
local check = H.check
H.useModPaths()
H.installClock(1000)
H.installModData()
H.installEvents()
H.installGetText()

local realRequire = require
require = function(name)
    if name:find("^TraditionalPreservation") then return realRequire(name) end
end
H.installMenus()
ISPanel = H.class("ISPanel")
ISCollapsableWindow = H.class("ISCollapsableWindow")
ItemTag = ItemTag or {}
ItemTag.UNCUT_FISH, ItemTag.SALT, ItemTag.FISH_MEAT = "uncut", "salt", "fishmeat"
function ZombRand() return 0 end
function getItemNameFromFullType(fullType) return (fullType:gsub("^[^.]*%.", "")) end

local newFood = dofile("tests/standins/food.lua")
function instanceItem(fullType) return newFood(fullType) end

dofile("42/media/lua/shared/TraditionalPreservationFishMeat.lua")
dofile("42/media/lua/shared/TraditionalPreservationFishMeatSmokehouse.lua")
-- The sausages' code (the Smokehouse's links), without vanilla's animal tables.
AnimalDefinitions, AnimalPartsDefinitions = { animals = {} }, { animals = {} }
for _, name in ipairs({ "Cow", "Pig", "Sheep", "Deer", "AnimalParts" }) do package.loaded["Definitions/animal/" .. name .. "Definitions"] = true end
dofile("42/media/lua/shared/TraditionalPreservationFishMeatBlood.lua")
dofile("42/media/lua/shared/TraditionalPreservationFishMeatSausage.lua")
dofile("42/media/lua/client/TraditionalPreservationFishMeatRackUI.lua")
local F, RackUI = TraditionalPreservationFishMeat, TraditionalPreservationFishMeatRackUI
local KEY = "IGUI_TraditionalPreservationFishMeat_"

local function valueOf(shown, label)
    for _, row in ipairs(shown.rows) do
        if row[1] == KEY .. label then return row[2] end
    end
end
local function hasNote(shown, text)
    for _, note in ipairs(shown.notes) do
        if note:find(text, 1, true) then return true end
    end
    return false
end

-- A frame in the open on a dry summer day.
local frame = F.HANGERS[102]
local ledger = F.getLedger()
ledger.temperature, ledger.seasonTemperature, ledger.wind, ledger.wetness = 22, 19, 0.3, 0
ledger.openRate, ledger.coldRate = 1, 1
local rack = {}
local function fish(fullType, weight, name)
    local item = newFood(fullType, { ActualWeight = weight, Calories = 100 })
    item.name = name
    return item
end
local salt = F.hangPiece(rack, fish(F.PRESSED_FISH, 1.5, "Walleye (Salt Cured)"), "Open", ledger, 1000)
local cold = F.hangPiece(rack, fish(F.GUTTED_FISH, 1, "Walleye (Gutted)"), "Open", ledger, 1000)
local bluegill = fish(F.PRESSED_FISH, 0.5, "Bluegill (Salt Cured)")
bluegill:getModData().fishName = "Bluegill"
local done = F.hangPiece(rack, bluegill, "Open", ledger, 1000)
salt.state.dried = F.DRY_HOURS * 0.6
done.doneHour, done.state.dried = 1000, F.DRY_HOURS

local shown = RackUI.view(rack, frame, "Open", ledger, 1000)
check("the place rows come first, with what it holds", shown.rows[1][1] == KEY .. "Place" and valueOf(shown, "Place") == "Open air"
    and valueOf(shown, "InfoHolds") == "3 of 200 pieces, 3.0 of 20 kg, up to 2.5 kg each")
check("air, wind and wetness in the open", valueOf(shown, "InfoAir") ~= nil and valueOf(shown, "Wind") ~= nil
    and valueOf(shown, "InfoWetness") == "0%")
check("a row a piece, by its name, with its icon", #shown.pieces == 3 and shown.pieces[1].name == "Walleye (Salt Cured)"
    and shown.pieces[1].icon == "icon:" .. F.PRESSED_FISH)
check("its share, and its tab: its Hang group, in the menu's order", math.abs(shown.pieces[1].share - 0.6) < 1e-6
    and shown.pieces[1].tab == "Salt Fish" and shown.pieces[2].tab == "Gutted Fish"
    and shown.pieces[1].tabOrder < shown.pieces[2].tabOrder)
check("a running piece's bar says its time left", shown.pieces[1].text:find("left", 1, true) ~= nil)
check("a done piece reads Done, full", shown.pieces[3].text == "Done" and shown.pieces[3].share == 1)
check("a done piece is named as it comes off (user, session 72), a running one as it was hung",
    shown.pieces[3].name == "Bluegill (Salt Dried)"
    and shown.pieces[3].icon == "icon:" .. F.SALT_DRIED and shown.pieces[1].icon == "icon:" .. F.PRESSED_FISH
    and shown.pieces[1].name == "Walleye (Salt Cured)")
check("the done note, and the weather's", hasNote(shown, "1 done") and hasNote(shown, "weather holds"))
check("the window's take lists: done ids and every id, and why Take Done waits", #shown.doneIds == 1 and shown.doneIds[1] == done.id
    and #shown.allIds == 3 and type(shown.waitText) == "string")
check("an empty rack's wait says nothing hangs", RackUI.view({}, frame, "Open", ledger, 1000).waitText == "Nothing hangs on it.")
check("every row has a popup", type(shown.pieces[1].popup) == "function" and type(shown.pieces[3].popup) == "function")
check("each row carries its piece's id, for its right-click Take", shown.pieces[1].pieceId ~= nil
    and shown.pieces[1].pieceId ~= shown.pieces[2].pieceId)

local rotten = F.hangPiece(rack, fish(F.PRESSED_FISH, 0.5, "Perch (Salt Cured)"), "Open", ledger, 1000)
rotten.state.spoiled, rotten.doneHour = 1, 1000
local row = RackUI.pieceRow(rotten, ledger, 1000)
check("a rotted piece reads Rotten", row.text == "Rotten" and row.share == 1)

local basement = RackUI.view({}, F.HANGERS[106], "Basement", ledger, 1000)
check("an empty Gantry in a basement: its own limits, no wind, the empty note", valueOf(basement, "InfoHolds") == "0 of 12 pieces, 0.0 of 100 kg, up to 15 kg each"
    and valueOf(basement, "Wind") == nil and valueOf(basement, "InfoWetness") == nil and hasNote(basement, "Nothing in it"))

-- The popup: method, what it comes out as, time left, and a spoilage warning when there is one.
local lines = {}
local layout = { addItem = function()
    local line = {}
    table.insert(lines, line)
    return { setLabel = function(_, text) line.label = text end, setValue = function(_, text) line.value = text end }
end, render = function() return 10 end }
local tooltip = { getFont = function() end, DrawText = function() end, adjustWidth = function() end, getLineSpacing = function() return 10 end,
    beginLayout = function() return layout end, endLayout = function() end, setHeight = function() end, setWidth = function() end,
    getWidth = function() return 100 end }
shown.pieces[1].popup(tooltip)
check("the popup says method, outcome and time left", #lines >= 3 and lines[1].value == "Salt drying"
    and lines[2].value == "SaltDriedFish" and lines[3].value:find("if the weather holds", 1, true) ~= nil)
lines = {}
shown.pieces[3].popup(tooltip)
check("a done piece's popup says Done", lines[3].value == "Done")

-- The menu's Hang rows: a row a kind by name, lightest first so the most fit, refusals with their reason.
local named = fish
local carried = { named(F.PRESSED_FISH, 0.5, "Bluegill (Salt Cured)"), named(F.PRESSED_FISH, 0.4, "Bluegill (Salt Cured)"),
    named(F.PRESSED_FISH, 3.1, "Walleye (Salt Cured)"), named(F.GUTTED_FISH, 1, "Perch (Gutted)") }
local rows = RackUI.hangRows({}, frame, "Open", carried)
check("a row a kind, by its name, in name order", #rows == 3 and rows[1].label == "Bluegill (Salt Cured)"
    and rows[2].label == "Perch (Gutted)" and rows[3].label == "Walleye (Salt Cured)")
local corned, country = newFood(F.CURED_MEAT, { ActualWeight = 0.4 }, 1), newFood(F.CURED_MEAT, { ActualWeight = 0.8 }, 0)
corned.name, country.name = "Steak (Corned)", "Beef (Country Cured)"
country:getModData().longCure = true
local sausage = newFood(F.BLOOD_SAUSAGE, { ActualWeight = 0.2 })
sausage.name = "Blood Sausage"
local groups = RackUI.hangGroups({}, frame, "Open", { country, carried[3], sausage, carried[1], carried[4], corned, carried[2] })
local function groupNames()
    local out = {}
    for _, group in ipairs(groups) do table.insert(out, group.group) end
    return table.concat(out, ",")
end
check("Hang groups in menu order: salt, gutted, corned, country, sausages", groupNames() == "salt,cold,corned,country,sausage"
    and groups[1].label == "Hang Salt Fish" and groups[4].label == "Hang Country Cured Meat")
check("a group holds its kinds", #groups[1].rows == 2 and groups[1].rows[1].label == "Bluegill (Salt Cured)" and #groups[2].rows == 1)
check("a group with a kind open isn't refused; one with none open is, with the reason", groups[1].refusal == nil
    and groups[4].refusal == getText(F.REFUSALS.countryCuredSmokehouse) and groups[5].refusal == getText(F.REFUSALS.sausageSmokehouse))
check("the pieces lightest first, all fitting", rows[1].room == 2 and rows[1].pieces[1]:getActualWeight() == 0.4
    and rows[1].refusal == nil)
check("its hover says what is carried and what fits", rows[1].help:find("2 Bluegill (Salt Cured) carried, 0.9 kg.", 1, true) ~= nil
    and rows[1].help:find("2 fit: it has room for 20.0 kg more.", 1, true) ~= nil)
check("a kind too heavy for a frame is refused, with every rack's limit", rows[3].room == 0
    and rows[3].refusal == "Too heavy for a frame: 3.1 kg. A frame takes pieces up to 2.5 kg, a Beam up to 5 kg, a Gantry up to 15 kg.")
local cellar = RackUI.hangRows({}, frame, "Basement", { named(F.GUTTED_FISH, 1, "Perch (Gutted)") })
check("gutted fish in a basement is refused for its still air", cellar[1].room == 0
    and cellar[1].refusal == getText(F.REFUSALS.noColdIndoors))
local nearlyFull = {}
for _ = 1, 7 do F.hangPiece(nearlyFull, fish(F.PRESSED_FISH, 2.5, "Big"), "Open", ledger, 1000) end
rows = RackUI.hangRows(nearlyFull, frame, "Open", { named(F.PRESSED_FISH, 2, "Walleye (Salt Cured)"),
    named(F.PRESSED_FISH, 2, "Walleye (Salt Cured)"), named(F.PRESSED_FISH, 0.4, "Walleye (Salt Cured)") })
check("only what fits the room left: 2.5 kg takes the 0.4 and one 2", rows[1].room == 2 and #rows[1].pieces == 2
    and rows[1].pieces[1]:getActualWeight() == 0.4)
F.hangPiece(nearlyFull, fish(F.PRESSED_FISH, 2.5, "Big"), "Open", ledger, 1000)
rows = RackUI.hangRows(nearlyFull, frame, "Open", { named(F.PRESSED_FISH, 0.4, "Walleye (Salt Cured)") })
check("a full frame: the row has no room, says so", rows[1].room == 0 and rows[1].refusal == nil and rows[1].noRoom == "Full: no room for another piece.")

-- The drop square's judgement: what it hangs (lightest first, by the menu's rules), its lines, and why the rest won't.
local judged = RackUI.dropJudge({}, frame, "Open", { fish(F.PRESSED_FISH, 0.5, "Bluegill (Salt Cured)"),
    fish(F.PRESSED_FISH, 0.4, "Bluegill (Salt Cured)") })
check("a drop it all takes: both, lightest first, no warning", #judged.take == 2 and judged.take[1]:getActualWeight() == 0.4
    and judged.lines[1] == "Drop to hang 2 of 2" and judged.lines[2] == "Room for 20.0 kg more" and #judged.lines == 2
    and judged.refused == nil)
judged = RackUI.dropJudge({}, frame, "Open", { fish(F.PRESSED_FISH, 0.5, "Bluegill (Salt Cured)"),
    fish(F.PRESSED_FISH, 3.1, "Walleye (Salt Cured)") })
check("a mixed drop: what it takes, and the line that some will be rejected", #judged.take == 1
    and judged.lines[1] == "Drop to hang 1 of 2" and judged.lines[3] == "Some items will be rejected."
    and judged.refused:find("Too heavy for a frame: 3.1 kg.", 1, true) == 1)
judged = RackUI.dropJudge({}, frame, "Open", { fish(F.PRESSED_FISH, 3.1, "Walleye (Salt Cured)") })
check("nothing it takes: the reason is the line", #judged.take == 0 and judged.lines[1]:find("Too heavy", 1, true) == 1)
local almost = {}
for _ = 1, 7 do F.hangPiece(almost, fish(F.PRESSED_FISH, 2.5, "Big"), "Open", ledger, 1000) end
judged = RackUI.dropJudge(almost, frame, "Open", { fish(F.PRESSED_FISH, 2, "A"), fish(F.PRESSED_FISH, 2, "B"), fish(F.PRESSED_FISH, 0.4, "C") })
check("more than the room: the lightest that fit, the rest refused as full", #judged.take == 2 and judged.take[1]:getActualWeight() == 0.4
    and judged.refused == "Full: no room for another piece." and judged.lines[3] == "Some items will be rejected.")

-- The settled look (all_info_mock): the band, the Station rows, the load's cells, a row's warning, the drop's cells.
local BAND = require("TraditionalPreservationCore/InfoWindow")
local function bandOf(pieces, place, weather)
    local word, text, look = RackUI.band(pieces, place, weather or ledger)
    return word:gsub("^" .. KEY, ""), text, look
end
local word, text, look = bandOf({}, "Open")
check("an empty rack's band: grey, how to hang", word == "RackBandEmpty" and text == "drag fish or meat onto the load to hang it"
    and look == BAND.BAND_IDLE)
local frameRack = {}
local drying = F.hangPiece(frameRack, fish(F.PRESSED_FISH, 1.5, "Walleye (Salt Cured)"), "Open", ledger, 1000)
local dried = F.hangPiece(frameRack, fish(F.PRESSED_FISH, 0.5, "Bluegill (Salt Cured)"), "Open", ledger, 1000)
drying.state.dried = F.DRY_HOURS * 0.3
dried.doneHour, dried.state.dried = 1000, F.DRY_HOURS
shown = RackUI.view(frameRack, frame, "Open", ledger, 1000)
word, text, look = shown.band[1]:gsub("^" .. KEY, ""), shown.band[2], shown.band[3]
check("drying in the open: green, the wind and how many done", word == "RackBandDrying" and text == "a good drying wind, 1 of 2 done"
    and look == BAND.BAND_WORKING)
word, text = bandOf(RackUI.view(frameRack, F.HANGERS[106], "Basement", ledger, 1000).pieces, "Basement")
check("drying below ground: no wind in the band", text == "1 of 2 done")
drying.doneHour = 1000
word, text = bandOf(RackUI.view(frameRack, frame, "Open", ledger, 1000).pieces, "Open")
check("all done: take them off", word == "RackDone" and text == "2 done: take them off")
drying.doneHour = nil
local stoppedRow = { stopped = "Rain", colour = {} }
word, text, look = bandOf({ stoppedRow, { colour = {} } }, "Open")
check("a piece stopped: amber, the reason and how many", word == "RackBandStopped" and text == "wet from rain, 1 of 2 stopped"
    and look == BAND.BAND_WAITING)
word, text, look = bandOf({ stoppedRow, { spoiling = true, colour = {} } }, "Open")
check("spoiling comes before stopped: red", word == "TubBandSpoiling" and text == "1 of 2 pieces spoiling" and look == BAND.BAND_AT_RISK)

local function stationValue(rows, label)
    for _, row in ipairs(rows) do if row[1] == KEY .. label then return row[2] end end
end
local open = shown.stationRows
check("the rack's own Station rows in the open: wind, wetness, heaviest piece (Place and Season are Core's)",
    #open == 3 and stationValue(open, "Wind") ~= nil and stationValue(open, "InfoWetness") == "0%"
    and stationValue(open, "RackPieces") == "up to 2.5 kg each" and stationValue(open, "Place") == nil)
local below = RackUI.stationRows(F.HANGERS[106], "Basement", ledger)
check("below ground: the heaviest piece only", #below == 1 and stationValue(below, "RackPieces") == "up to 15 kg each")
check("the Place row's temperature is the place's own", shown.place == "Open" and shown.temperature == F.ownTemperature(ledger, "Open"))

local load = shown.holding
check("the load as cells: kg and pieces against the frame's", load.kind == "cells" and load.amount == "2.0 / 20 kg"
    and load.state == "2 of 200 pieces" and math.abs(load.share - 0.1) < 1e-6)
check("one kind hung: one part, fish", #load.parts == 1 and load.parts[1].pattern == RackUI.PATTERNS.salt
    and math.abs(load.parts[1].weight - 2) < 1e-6)
local mixed = {}
F.hangPiece(mixed, fish(F.PRESSED_FISH, 1, "Walleye (Salt Cured)"), "Open", ledger, 1000)
F.hangPiece(mixed, fish(F.CURED_MEAT, 2, "Beef (Corned)"), "Covered", ledger, 1000)
local parts = RackUI.holding(mixed, F.HANGERS[106]).parts
check("fish and meat: a part each, by weight", #parts == 2 and parts[1].pattern == RackUI.PATTERNS.salt
    and parts[2].pattern == RackUI.PATTERNS.meat and parts[2].weight == 2)
check("an empty rack's cells have no parts", RackUI.holding({}, frame).parts == nil and RackUI.holding({}, frame).share == 0)
local gantry = RackUI.holding({ pieces = { { weight = 1, method = "meat" }, { weight = 1, method = "meat" } } }, F.HANGERS[106])
check("a Gantry fills by count when that is fuller (2 of 12 pieces)", math.abs(gantry.share - 2 / 12) < 1e-6)

check("a running piece has no warning", RackUI.pieceRow(drying, ledger, 1000).warning == nil)
ledger.openRate, ledger.wetness = 0, 0.8
local wet = RackUI.pieceRow(drying, ledger, 1000)
check("rain stops a piece in the open: its warning says why, its bar its share", wet.warning == "Wet: rain"
    and wet.stopped == "Rain" and wet.text == "30%")
ledger.openRate, ledger.wetness = 1, 0
check("a done piece has no warning", RackUI.pieceRow(dried, ledger, 1000).warning == nil)
local rottenRow = RackUI.pieceRow(rotten, ledger, 1000)
check("a rotted piece counts as spoiling", rottenRow.spoiling == true and rottenRow.text == "Rotten")

judged = RackUI.dropJudge({}, frame, "Open", { fish(F.PRESSED_FISH, 2, "A"), fish(F.PRESSED_FISH, 2, "B") })
check("a drop shows the cells it fills, in its pattern: 4 of 20 kg is one cell", judged.cells == 1
    and judged.pattern == RackUI.PATTERNS.salt)
judged = RackUI.dropJudge({}, frame, "Open", { fish(F.PRESSED_FISH, 3.1, "Walleye (Salt Cured)") })
check("nothing taken fills no cells", judged.cells == 0 and judged.pattern == nil)

-- Smokehouse Info (S3): the fire among the place rows, each piece's own smoke under its bar, a link's popup.
local SHED = require("TraditionalPreservationCore/Smokehouse").PLACE
local CHAMBER = F.CHAMBER_HANGER
local shed = {}
local smoked = F.hangPiece(shed, fish(F.PRESSED_FISH, 1, "Walleye (Salt Cured)"), SHED, ledger, 1000)
smoked.state.coldSmokeHours = 12
local cooking = F.hangPiece(shed, fish(F.PRESSED_FISH, 1, "Pike (Salt Cured)"), SHED, ledger, 1000)
cooking.state.hotSmokeHours = 2
local link = newFood(F.BLOOD_SAUSAGE, { ActualWeight = 0.2, OffAge = 5 })
link.name, link.cooked = "Blood Sausage", true
local hung = F.hangPiece(shed, link, SHED, ledger, 1000)
shown = RackUI.view(shed, CHAMBER, SHED, ledger, 1000, "stoked")
check("Smokehouse Info: what it holds by the Smokehouse's limits, and the fire", valueOf(shown, "InfoHolds") == "3 of 150 pieces, 2.2 of 90 kg, up to 15 kg each"
    and valueOf(shown, "InfoFire") == "Stoked (hot)")
check("a rack has no fire row", valueOf(RackUI.view({}, frame, "Open", ledger, 1000), "InfoFire") == nil)
check("a fish's smoke under its bar", shown.pieces[1].note == "12.0 of 24 h of smoke")
smoked.state.smokeFrom = 1
check("joined on a cool day, no more", RackUI.smokeNote(smoked, 1000, { temperature = 15 }) == "12.0 of 24 h of smoke")
check("over 15 C: too warm to count", RackUI.smokeNote(smoked, 1000, { temperature = 18 })
    == "12.0 of 24 h of smoke, too warm to count (over 15°C)")
smoked.state.smokeFrom = nil
check("no fire joined: nothing said of the warmth", RackUI.smokeNote(smoked, 1000, { temperature = 18 }) == "12.0 of 24 h of smoke")
check("a run cooking it comes first", shown.pieces[2].note:find("^2%.0 of %d+ h stoked in a row, 0%.0 of 24 h of smoke$") ~= nil)
check("a link's smoke and its days to stale", shown.pieces[3].note:find("^0%.0 of %d+ h of smoke, stale in [%w ]+[hd]") ~= nil
    and shown.pieces[3].tab == "Sausages")
check("a rack's piece has no line under its bar", RackUI.pieceRow(salt, ledger, 1000).note == nil)
-- Out of the Smokehouse, dry curing meat says the smoke it brought and what it comes off as by it.
local beam = {}
local cellarMeat = newFood(F.CURED_MEAT, { ActualWeight = 0.8 }, 0)
cellarMeat.name = "Beef (Country Cured)"
cellarMeat:getModData().longCure = true
local cellar = F.hangPiece(beam, cellarMeat, "Basement", ledger, 1000)
check("meat hung with no smoke: no line", RackUI.pieceRow(cellar, ledger, 1000).note == nil)
cellar.state.coldSmokeHours = cellar.state.smokeNeed + 5
check("with its hours of smoke it comes off smoked", RackUI.pieceRow(cellar, ledger, 1000).note
    == string.format("%.1f of %.0f h of smoke: comes off smoked", cellar.state.smokeNeed + 5, cellar.state.smokeNeed))
cellar.state.coldSmokeHours = 1
check("short of them, air dried", RackUI.pieceRow(cellar, ledger, 1000).note
    == string.format("1.0 of %.0f h of smoke: comes off air dried", cellar.state.smokeNeed))
salt.state.coldSmokeHours = salt.state.smokeNeed
check("salt fish out of the shed with its smoke comes off smoked", RackUI.pieceRow(salt, ledger, 1000).note
    == string.format("%.1f of %.0f h of smoke: comes off smoked", salt.state.smokeNeed, salt.state.smokeNeed))
salt.state.coldSmokeHours = 1
check("short of it, Salt Dried", RackUI.pieceRow(salt, ledger, 1000).note
    == string.format("1.0 of %.0f h of smoke: comes off Salt Dried", salt.state.smokeNeed))
salt.state.coldSmokeHours = 0
lines = {}
shown.pieces[3].popup(tooltip)
check("a link's popup: its smoking, what it comes down as, the fire, when it goes stale", lines[1].value == "Cold smoking (blood sausage)"
    and lines[2].value == "BloodSausage" and lines[3].label == "Stone Hearth:" and lines[4].value:find("goes stale in", 1, true) ~= nil)
groups = RackUI.hangGroups(shed, CHAMBER, SHED, { named(F.GUTTED_FISH, 1, "Perch (Gutted)"), sausage, country })
check("the Smokehouse's Hang groups: gutted fish refused for its still air, Country Cured and sausages open", groupNames() == "cold,country,sausage"
    and groups[1].refusal == getText(F.REFUSALS.noColdIndoors) and groups[2].refusal == nil and groups[3].refusal == nil)
check("too heavy for the Smokehouse names its own limit", RackUI.refusalText(F.REFUSALS.tooHeavy, CHAMBER, fish(F.PRESSED_FISH, 15.5))
    == "Too heavy for the Smokehouse: 15.5 kg. It takes pieces up to 15 kg.")
check("a link has no hours left to wait on", RackUI.soonestHours({ pieces = { hung } }, ledger) == nil)

-- The hover's keeping lines for a piece still hanging (TP Core's row.keepLines): its state there, not the item's
-- clock "here" (user, 2026-12-10), then how the item keeps if taken off now; a done piece keeps the item's own.
local standIn = { age = 1, offAge = 7, offAgeMax = 14 }
function standIn:isRotten() return false end
function standIn:getAge() return self.age end
function standIn:getOffAge() return self.offAge end
function standIn:getOffAgeMax() return self.offAgeMax end
local plainInstanceof = instanceof
function instanceof(object, class) return object == standIn and class == "Food" or (plainInstanceof and plainInstanceof(object, class)) end
local quiet = F.hangPiece(rack, fish(F.GUTTED_FISH, 1, "Perch (Gutted)"), "Open", ledger, 1000)
local kept = RackUI.pieceRow(quiet, ledger, 1000).keepLines(standIn)
check("a piece not spoiling says so, then its keeping once off", kept[1] == "Not spoiling while it hangs."
    and kept[2]:find("^Taken off: fresh") ~= nil, kept[1])
quiet.state.spoiled = 0.11
-- A piece taken off part way: its tooltip says how far it dried.
local partDried = { getModData = function() return { [F.HUNG_KEY] = { share = 0.53, dried = 100, method = "salt" } } end }
check("a part-dried piece's tooltip reads its dryness", RackUI.driedLine(partDried) == "IGUI_TraditionalPreservationFishMeat_DriedSoFar 53%"
    or tostring(RackUI.driedLine(partDried)):find("53%%", 1) ~= nil)
check("any other item has no such line", RackUI.driedLine({ getModData = function() return {} end }) == nil)
kept = RackUI.hangingLines(quiet, ledger, nil)
check("spoiled earlier, not now: the share so far", kept[1] == "Not spoiling now; 11% spoiled while hanging.", kept[1])
ledger[F.totalKey("rawSpoil", "Open") .. "On"] = true
kept = RackUI.hangingLines(quiet, ledger, nil)
check("spoiling in a warm spell: the share so far, the rate now and why, then less as it dries",
    kept[1] == "Spoiling while it hangs: 11% so far, 50% a day now (over 10°C)."
    and kept[2]:find("Less as it dries", 1, true) ~= nil, kept[1])
ledger[F.totalKey("rawSpoil", "Open") .. "On"] = nil
check("a done piece keeps the item's own lines", RackUI.pieceRow(done, ledger, 1000).keepLines(standIn) == nil)

-- Spoiling now, its rate and cap (F.spoilNow; user, 2026-12-15: stockfish in hard frost read as not spoiling)
local near = H.near
local frosty = { temperature = -9, coldWetness = 0 }
local fresh = { place = "Open", dried = 0, spoiled = 0 }
local now = F.spoilNow(fresh, frosty, "cold")
check("fresh stockfish in hard frost spoils: 0.1 per 72 h, capped at 25%", now.why == "Frost"
    and near(now.perHour, 0.1 / 72) and now.cap == 0.25 and RackUI.perDay(now.perHour) == "3.3%")
check("at the cap, frost harms it no more", F.spoilNow({ place = "Open", dried = 0, spoiled = 0.25 }, frosty, "cold").perHour == 0)
check("past a fifth dried (30%), frost no longer harms it", F.spoilNow({ place = "Open", dried = F.COLD_DRY_HOURS * 0.31,
    spoiled = 0 }, frosty, "cold").perHour == 0)
check("in a light frost (-3 C), none", F.spoilNow(fresh, { temperature = -3, coldWetness = 0 }, "cold").perHour == 0)
local warmKey = F.totalKey("hangWarm", "Basement")
local warmCellar = { [warmKey .. "Rate"] = 1 / 168 }
local function meatNow(dried)
    return F.spoilNow({ place = "Basement", dried = dried, cureNeed = 100, longStack = true }, warmCellar, "meat")
end
check("meat too warm spoils by how wet it still is, squared: fresh in full, half dry a quarter, dry none",
    meatNow(0).why == "TooWarm" and near(meatNow(0).perHour, 1 / 168) and near(meatNow(50).perHour, 1 / 168 / 4)
    and meatNow(100).perHour == 0 and meatNow(0).cap == nil)
check("the hover names meat's own 20 C, not unsalted fish's 10", (function()
    local key = F.totalKey("hangWarm", "Basement") .. "Rate"
    local was = ledger[key]
    ledger[key] = 1 / 168
    local lines = RackUI.hangingLines(cellar, ledger, nil)
    ledger[key] = was
    return lines[1]:find("(over 20°C)", 1, true) ~= nil
end)())
local band = { RackUI.band({ { spoiling = true, spoilPerHour = 0.1 / 72, spoilCap = 0.25, colour = {} }, { colour = {} } }, "Open", { wind = 0 }) }
check("a piece all but dry, spoiling under 0.05% a day, doesn't count as spoiling", (function()
    local dry = F.spoilNow({ place = "Basement", dried = 99.9, cureNeed = 100, longStack = true }, warmCellar, "meat")
    local wet = F.spoilNow({ place = "Basement", dried = 90, cureNeed = 100, longStack = true }, warmCellar, "meat")
    return dry.perHour == 0 and dry.why == nil and wet.perHour > 0
end)())
check("the band gives the fastest rate and the cap", band[2] == "1 of 2 pieces spoiling, up to 3.3% a day, 25% at most", band[2])
band = { RackUI.band({ { spoiling = true, spoilPerHour = 1 / 48, colour = {} } }, "Basement", {}) }
check("no cap: the rate alone", band[2] == "1 of 1 pieces spoiling, up to 50% a day", band[2])

H.done()
