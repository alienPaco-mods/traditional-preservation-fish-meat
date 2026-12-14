-- Traditional Preservation (Fish & Meat): the pallet's placement rules, the hourly renaming of fish and crocks, the
-- natural freezer's looks, Rinse at Sink, Tie / Untie Bale and the Stockfish Pallet's menu. The racks and the
-- Smokehouse's hanging are TP Core's (RackUI: this mod's pieces in their menu and window in ...RackUI.lua); the Salting
-- Tub is TP Core's (this mod's words for it in ...TubUI.lua).
local UI = require "TraditionalPreservationCore/UI"
local PiecesUI = require "TraditionalPreservationCore/PiecesUI"
local Transfer = require "TraditionalPreservationCore/Transfer"
local Action = require "TraditionalPreservationCore/Action"
local PlaceKeepingUI = require "TraditionalPreservationCore/PlaceKeepingUI"
local Frost = require "TraditionalPreservationCore/Frost"
local FluidAgeing = require "TraditionalPreservationCore/FluidAgeing"
local KeepingTooltip = require "TraditionalPreservationCore/KeepingTooltip"
local Weather = require "TraditionalPreservationCore/Weather"
local Tiles = require "TraditionalPreservationFishMeat/Tiles"
require "TimedActions/TPFMScoopPotted"
local F = TraditionalPreservationFishMeat

-- The pallet keeps out of a door's front, at any fill (TP Core keeps its racks out).
UI.keepDoorsFree({ Tiles.PALLET })
UI.keepDoorsFree(Tiles.PALLET_STACKS)

-- Fish names and the stockfish's ripeness follow the days: the player's own things every hour, and any
-- container as soon as the inventory windows show it.
-- Crocks of Potted Meat catch up on their keeping the same way (F.keepCrock), and the foods kept by place
-- (F.keepFood) before their names, as a stockfish's ripeness or a ham's ageing reads the age. A stockfish's weight
-- is brought in line with whether it lies in a bale (F.weighForBale), for one that left it by any other way.
-- One look through the container (and the bags in it) finds all three; a kept food with no stages (the smoked
-- sausages and their slices) is looked at without a rename.
local function looked(item)
    local fullType = item:getFullType()
    return F.STAGES[fullType] ~= nil or F.KEPT_TYPES[fullType] ~= nil or fullType == F.CROCK or fullType == F.SOFTENED_GLUE
end

local function renameIn(container)
    if not container then return end
    local items = container:getAllEvalRecurse(looked)
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if item:getFullType() == F.CROCK then
            F.keepCrock(item)
        elseif item:getFullType() == F.SOFTENED_GLUE then
            -- Softened Glue gone off is thrown out, as wet glue was (F.SOFTENED_GLUE_HOURS).
            if F.softenedGlueOff(item) then Action.removeItem(item) end
        else
            F.keepFood(item)
            if F.STAGES[item:getFullType()] then
                F.rename(item)
                F.weighForBale(item)
            end
        end
    end
end

Events.EveryHours.Add(function()
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player then renameIn(player:getInventory()) end
    end
end)

Events.OnRefreshInventoryWindowContainers.Add(function(page, reason)
    if reason ~= "end" then return end
    for _, button in ipairs(page.backpacks or {}) do renameIn(button.inventory) end
end)

-- A crock or a food kept by place is looked at as it is moved, while it is still where it was, so its time there
-- counts at that place.
Transfer.before(function(_, item)
    if item:getFullType() == F.CROCK then F.keepCrock(item) else F.keepFood(item) end
end)

-- A stockfish dragged into a bale weighs less there, and one dragged out its own weight again.
Transfer.after(function(_, item) F.weighForBale(item) end)

-- A crock's tooltip says how long it keeps where it is (TP Core's KeepingTooltip), and a food kept by place's; with
-- keeping by place off (or burnt) the food reads vanilla's clock.
KeepingTooltip.add({ [F.CROCK] = true }, function(item) return KeepingTooltip.keeperLines(F.POTTED, item) end)
KeepingTooltip.add(F.KEPT_TYPES, function(item)
    local keeper = F.keptKeeper(item)
    if not keeper or not keeper.enabled() then return KeepingTooltip.clockLines(item) end
    return KeepingTooltip.keeperLines(keeper, item)
end)

-- Loose raw meat and fish catch up on their keeping whenever they are looked at or moved (TP Core's PlaceKeepingUI).
PlaceKeepingUI.watch({ keep = F.keepFrozen }, F.frostKeptTypes())

-- Raw meat and fish say how long they keep where they are, on the raw curve (F.rawAgeRate at the place's temperature:
-- "Keeps here, frozen" at -6 C, not vanilla's 48 hours; user, 2026-12-20). A powered fridge or freezer is vanilla's,
-- as are burnt pieces and the setting off.
function F.rawForecast(item, place)
    if not instanceof(item, "Food") or item:isRotten() or item:isBurnt() then return nil end
    local offAge, offAgeMax = item:getOffAge(), item:getOffAgeMax()
    if not offAgeMax or offAgeMax >= 1e8 then return nil end
    place = place or FluidAgeing.placeOfItem(item)
    local celsius, rate
    if place == FluidAgeing.FRIDGE or place == FluidAgeing.FREEZER or not F.frostKeepsMeat() then
        rate = FluidAgeing.vanillaRate(place)
        celsius = place == FluidAgeing.FRIDGE and FluidAgeing.FRIDGE_C or nil
    else
        celsius = Weather.placeTemperature(Frost.ledger(), place)
        rate = F.rawAgeRate(celsius) * FluidAgeing.foodRotSpeed()
    end
    local age = item:getAge()
    local function days(left) return rate > 0 and math.max(left, 0) / rate or math.huge end
    return { place = place, celsius = celsius, rate = rate, stale = age < offAge and days(offAge - age) or nil,
        rotten = days(offAgeMax - age) }
end
KeepingTooltip.add(F.frostKeptTypes(), function(item)
    local forecast = F.rawForecast(item)
    return forecast and KeepingTooltip.forecastLines(forecast) or nil
end)

-- Rinse at Sink: the Rinse recipe takes carried water, and this takes it from the nearest sink, bathtub, barrel or
-- well of clean water, walking there. It goes in the fish's own submenu, beside the recipe, for every selected fish.
local function onRinse(playerObj, fish, source)
    for _, item in ipairs(fish) do ISInventoryPaneContextMenu.transferIfNeeded(playerObj, item) end
    if not luautils.walkAdj(playerObj, source:getSquare(), true) then return end
    for _, item in ipairs(fish) do ISTimedActionQueue.add(TPFMRinse:new(playerObj, item, source)) end
end

-- The submenu named after the fish that holds its recipes (TP Core's UI.itemSubMenu).
local fishSubMenu = UI.itemSubMenu

local function onFillRinseMenu(playerNum, context, items)
    local fish = UI.selectedItems(items, F.canRinse)
    if #fish == 0 then return end
    local playerObj = getSpecificPlayer(playerNum)
    local source = F.findWaterSource(playerObj, F.RINSE_LITRES)
    if not source then return end
    local option = fishSubMenu(context, fish[1]):addOption(getText("ContextMenu_TraditionalPreservationFishMeat_RinseAtSink"), playerObj, onRinse, fish, source)
    option.iconTexture = fish[1]:getTexture()
    UI.tooltip(option, getText("Tooltip_TraditionalPreservationFishMeat_RinseAtSink", tostring(#fish), string.format("%.2f", F.RINSE_LITRES * #fish)))
end

Events.OnFillInventoryObjectContextMenu.Add(onFillRinseMenu)

-- Soak at Sink, as Rinse at Sink: salt dried fish, stockfish and charque, with the water from the nearest sink,
-- bathtub, barrel or well instead of a carried container, in the piece's own submenu.
local function onSoak(playerObj, pieces, source)
    for _, item in ipairs(pieces) do ISInventoryPaneContextMenu.transferIfNeeded(playerObj, item) end
    if not luautils.walkAdj(playerObj, source:getSquare(), true) then return end
    for _, item in ipairs(pieces) do ISTimedActionQueue.add(TPFMSoak:new(playerObj, item, source)) end
end

local function onFillSoakMenu(playerNum, context, items)
    local pieces = UI.selectedItems(items, F.canSoak)
    if #pieces == 0 then return end
    local playerObj = getSpecificPlayer(playerNum)
    local source = F.findWaterSource(playerObj, F.SOAK_LITRES)
    if not source then return end
    local option = fishSubMenu(context, pieces[1]):addOption(getText("ContextMenu_TraditionalPreservationFishMeat_SoakAtSink"), playerObj, onSoak, pieces, source)
    option.iconTexture = pieces[1]:getTexture()
    UI.tooltip(option, getText("Tooltip_TraditionalPreservationFishMeat_SoakAtSink", tostring(#pieces), string.format("%.0f", F.SOAK_LITRES * #pieces)))
end

Events.OnFillInventoryObjectContextMenu.Add(onFillSoakMenu)

-- Soak at Sink on the water source's own menu too: a row a kind of soakable piece in reach (as a craft sees it:
-- carried, in bags, in the containers and on the floor round you), each One (the nearest to going stale) or All (as
-- many as the water allows, a litre each), after walking there. Soaking can't be undone, so all of a larder's needs
-- picking out.
-- The clicked objects are not always the sink: like vanilla's menu, every object on their squares is looked at.
local function clickedWaterSource(worldobjects, litres)
    local seen = {}
    for _, clicked in ipairs(worldobjects) do
        local square = clicked.getSquare and clicked:getSquare()
        if F.isWaterSource(clicked, litres) then return clicked end
        if square and not seen[square] then
            seen[square] = true
            local isoObjects = square:getObjects()
            for i = 0, isoObjects:size() - 1 do
                if F.isWaterSource(isoObjects:get(i), litres) then return isoObjects:get(i) end
            end
        end
    end
end

local function onFillSinkSoakMenu(playerNum, context, worldobjects, test)
    local source = clickedWaterSource(worldobjects, F.SOAK_LITRES)
    if not source then return end
    local playerObj = getSpecificPlayer(playerNum)
    local pieces = UI.findItems(playerObj, F.canSoak)
    if #pieces == 0 then return end
    if test then return true end
    local room = math.floor(source:getFluidAmount() / F.SOAK_LITRES)
    local byKind, kinds = {}, {}
    for _, piece in ipairs(pieces) do
        local kind = piece:getFullType()
        if not byKind[kind] then
            byKind[kind] = {}
            table.insert(kinds, kind)
        end
        table.insert(byKind[kind], piece)
    end
    table.sort(kinds)
    local option = context:addOption(getText("ContextMenu_TraditionalPreservationFishMeat_SoakAtSink"))
    option.iconTexture = pieces[1]:getTexture()
    local sub = context:getNew(context)
    context:addSubMenu(option, sub)
    for _, kind in ipairs(kinds) do
        local list = PiecesUI.oldestFirst(byKind[kind], function(item) return item:getOffAge() - item:getAge() end)
        for n = #list, room + 1, -1 do table.remove(list, n) end
        local row = PiecesUI.row(sub, { label = getItemNameFromFullType(kind), room = room, pieces = list,
            help = getText("Tooltip_TraditionalPreservationFishMeat_SoakAtSinkKind", tostring(F.SOAK_LITRES)) },
            function(chosen) onSoak(playerObj, chosen, source) end)
        row.iconTexture = list[1]:getTexture()
    end
end

Events.OnFillWorldObjectContextMenu.Add(onFillSinkSoakMenu)

-- Tie a Bale on selected stockfish, in the fish's submenu, and Untie Bale on a bale. The fish, the cord and the
-- bale come into the main inventory first.
local function onTieBale(playerObj, fish, cordItem, cord)
    for _, item in ipairs(fish) do ISInventoryPaneContextMenu.transferIfNeeded(playerObj, item) end
    ISInventoryPaneContextMenu.transferIfNeeded(playerObj, cordItem)
    ISTimedActionQueue.add(TPFMTieBale:new(playerObj, fish, cordItem, cord))
end

local function onUntieBale(playerObj, bales)
    for _, bale in ipairs(bales) do
        ISInventoryPaneContextMenu.transferIfNeeded(playerObj, bale)
        ISTimedActionQueue.add(TPFMUntieBale:new(playerObj, bale))
    end
end

local function isBale(item)
    return item:getFullType() == F.BALE_TYPE
end

local function onFillBaleMenu(playerNum, context, items)
    local playerObj = getSpecificPlayer(playerNum)
    local fish = F.baleLoad(UI.selectedItems(items, F.isStockfish))
    if #fish > 0 then
        local cordItem, cord = F.findCord(playerObj:getInventory())
        local option = fishSubMenu(context, fish[1]):addOption(getText("ContextMenu_TraditionalPreservationFishMeat_TieBale"), playerObj, onTieBale, fish, cordItem, cord)
        option.iconTexture = getTexture("Item_StockfishBale")
        if cord then
            local weight = 0
            for _, item in ipairs(fish) do weight = weight + item:getActualWeight() end
            UI.tooltip(option, getText("Tooltip_TraditionalPreservationFishMeat_TieBale", tostring(#fish), string.format("%.1f", weight), cordItem:getDisplayName()))
        else
            UI.refuse(option, getText("Tooltip_TraditionalPreservationFishMeat_TieBaleNoCord"))
        end
    end
    local bales = UI.selectedItems(items, isBale)
    if #bales > 0 then
        local option = context:addOption(getText("ContextMenu_TraditionalPreservationFishMeat_UntieBale"), playerObj, onUntieBale, bales)
        option.iconTexture = getTexture("Item_StockfishBale")
        local cord = F.cordByKey(bales[1]:getModData().cord) or F.BALE_CORDS[1]
        UI.tooltip(option, getText("Tooltip_TraditionalPreservationFishMeat_UntieBale", getItemNameFromFullType(cord.type)))
    end
end

Events.OnFillInventoryObjectContextMenu.Add(onFillBaleMenu)

-- Scoop Out a Portion on a Crock of Potted Meat: about 500 kcal for a stew or a stir fry (F.scoopPotted), the crock
-- into the main inventory first. The row says how much the next scoop is (the last is what is left).
local function onScoop(playerObj, crock)
    ISInventoryPaneContextMenu.transferIfNeeded(playerObj, crock)
    ISTimedActionQueue.add(TPFMScoopPotted:new(playerObj, crock))
end

local function onFillCrockMenu(playerNum, context, items)
    local crock = UI.firstSelected(items, function(item) return item:getFullType() == F.CROCK end)
    if not crock or F.crockPortions(crock) < F.POTTED_EMPTY then return end
    local kcal = math.min(F.POTTED_PORTION_KCAL, crock:getCalories())
    local option = context:addOption(getText("ContextMenu_TraditionalPreservationFishMeat_ScoopPotted"),
        getSpecificPlayer(playerNum), onScoop, crock)
    option.iconTexture = getTexture("media/textures/Item_PottedMeatPortion.png")
    UI.tooltip(option, UI.say("Tooltip_TraditionalPreservationFishMeat_ScoopPotted", string.format("%.0f", kcal),
        string.format("%.0f", crock:getCalories())))
end

Events.OnFillInventoryObjectContextMenu.Add(onFillCrockMenu)

-- The Stockfish Pallet has no window: its right-click menu says what it does where it stands.
local PALLET_PLACES = { [F.PALLET_AIRED] = "IGUI_TraditionalPreservationFishMeat_PalletAired", [F.PALLET_ROOM] = "IGUI_TraditionalPreservationFishMeat_PalletRoom" }

local function onFillPalletMenu(playerNum, context, worldobjects, test)
    for _, isoObject in ipairs(worldobjects) do
        local sprite = isoObject:getSprite()
        if sprite and sprite:getName() == Tiles.PALLET then
            if test then return end
            local speed = F.palletSpeed(Weather.placeOf(isoObject))
            local text = PALLET_PLACES[speed]
                and getText("ContextMenu_TraditionalPreservationFishMeat_PalletSpeed", tostring(speed), getText(PALLET_PLACES[speed]))
                or getText("ContextMenu_TraditionalPreservationFishMeat_PalletNoSpeed")
            local option = context:addOption(text)
            option.iconTexture = getTexture("Item_StockfishPallet")
            UI.tooltip(option, getText("Tooltip_craft_stockfishPalletDesc"))
            return
        end
    end
end

Events.OnFillWorldObjectContextMenu.Add(onFillPalletMenu)

-- The pallet's own icon in the loot window, not vanilla's shelves (its container type: tools/build_tileset.py).
UI.containerIcon("stockfishpallet", "media/textures/Container_StockfishPallet.png")
