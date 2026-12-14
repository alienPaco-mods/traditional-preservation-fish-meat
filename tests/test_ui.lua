-- Checks the mod's menus and placement rules outside the game (not the racks' and the tub's: test_rack_menu,
-- test_tub; picking the tub up is TP Core's, its test_salting_tub). Run from the mod folder: luajit tests/test_ui.lua
local H = dofile((os.getenv("TPCORE") or "../TraditionalPreservationCore") .. "/tests/harness.lua")
H.useModPaths()
ModData = { getOrCreate = function() return {} end }
local handlers = {}
-- Each event calls its handlers in the order they were added, as the game does.
Events = setmetatable({}, { __index = function(_, name) return { Add = function(handler)
    local before = handlers[name]
    handlers[name] = before and function(...) before(...) return handler(...) end or handler
end } end })
-- The mod's own modules load for real, vanilla's are left out.
local realRequire = require
require = function(name)
    if name:find("^TraditionalPreservationFishMeat") or name:find("^TraditionalPreservationCore/") then return realRequire(name) end
end
dofile("42/media/lua/shared/TraditionalPreservationFishMeat.lua")
dofile("42/media/lua/shared/TraditionalPreservationFishMeatPotted.lua")
for _, name in ipairs({ "Cow", "Pig", "Sheep", "Deer", "AnimalParts" }) do package.loaded["Definitions/animal/" .. name .. "Definitions"] = true end
dofile("42/media/lua/shared/TraditionalPreservationFishMeatBlood.lua")

function getPlayer() return "player" end
function getText(key) return key end
function getTexture(name) return name end
instanceof = function() return true end
ArrayList = { new = function() return H.list({}) end }
ISMoveableSpriteProps = {}
function ISMoveableSpriteProps:canPlaceMoveable() return true end
function ISMoveableSpriteProps:canPickUpMoveable() return true end
function ISMoveableSpriteProps:getInfoPanelFlagsPerTile() end
dofile("42/media/lua/client/TraditionalPreservationFishMeatUI.lua")


local check = H.check

local list = H.list

-- The game can't format a bare %, so a line's own percent sign belongs in the value it is given.
local translations = io.open("42/media/lua/shared/Translate/EN/IG_UI.json"):read("*a")
check("translations have no bare percent signs", not translations:find("%%%D"))

-- Picked-up beams can't be put down in a room
-- An empty map round the square: no door opens onto it.
local function emptyCell() return { getGridSquare = function() return nil end } end
local function placing(spriteName, inRoom)
    local realCell = getCell
    getCell = emptyCell
    local square = { isInARoom = function() return inRoom end, getX = function() return 0 end, getY = function() return 0 end,
        getZ = function() return 0 end }
    local fits = ISMoveableSpriteProps.canPlaceMoveable({ spriteName = spriteName }, nil, square, nil)
    getCell = realCell
    return fits
end
-- The racks are TP Core's since 0.1.85 (RACK_SPRITES: the frame, the Beam, the Gantry, each S then E).
local RACKS = require("TraditionalPreservationCore/Tiles").RACK_SPRITES
check("a Gantry and a Hanging Beam can be put down in a room", placing(RACKS[6], true)
    and placing(RACKS[5], true) and placing(RACKS[3], true))
check("but can outdoors or under an open roof", placing(RACKS[5], false))
check("and the frame can go anywhere", placing(RACKS[1], true))

-- Names follow the days in any container the inventory shows
local renamed = {}
local fakeFish = { fullType = "TraditionalPreservationFishMeat.ColdDriedFish" }
function fakeFish:getFullType() return self.fullType end
local plainItem = { getFullType = function() return "Base.Carrots" end }
local container = {}
function container:getAllEvalRecurse(wanted)
    local found = {}
    for _, item in ipairs({ fakeFish, plainItem }) do if wanted(item) then table.insert(found, item) end end
    return H.list(found)
end
local F = TraditionalPreservationFishMeat
local realRename = F.rename
F.rename = function(item) table.insert(renamed, item) end
-- A stockfish's weight is put in line with its bale in the same look (F.weighForBale).
local weighed = {}
local realWeighForBale = F.weighForBale
F.weighForBale = function(item) table.insert(weighed, item) end
-- The foods kept by place catch up in the same look, before their names (F.keepFood).
local keptFoods = {}
local realKeepFood = F.keepFood
F.keepFood = function(item) table.insert(keptFoods, item) end
handlers.OnRefreshInventoryWindowContainers({ backpacks = { { inventory = container } } }, "begin")
check("names wait for the window to finish refreshing", #renamed == 0)
handlers.OnRefreshInventoryWindowContainers({ backpacks = { { inventory = container } } }, "end")
check("then every fish stage in each shown container is renamed", #renamed == 1 and renamed[1] == fakeFish)
check("and weighed for its bale", #weighed == 1 and weighed[1] == fakeFish)
check("each looked at for its keeping by place first", #keptFoods == 1 and keptFoods[1] == fakeFish)
check("and the player's things every hour", handlers.EveryHours ~= nil)
-- A crock in the same look catches up on its keeping instead (F.keepCrock).
local kept = {}
local crock = { getFullType = function() return F.CROCK end }
local realKeep = F.keepCrock
F.keepCrock = function(item) table.insert(kept, item) end
function container:getAllEvalRecurse(wanted)
    local found = {}
    for _, item in ipairs({ fakeFish, crock, plainItem }) do if wanted(item) then table.insert(found, item) end end
    return H.list(found)
end
renamed = {}
handlers.OnRefreshInventoryWindowContainers({ backpacks = { { inventory = container } } }, "end")
check("one look finds the crocks too, kept and not renamed", #kept == 1 and kept[1] == crock and #renamed == 1)
-- A smoked sausage keeps by place but has no stages: looked at for its keeping, never renamed (a sausage left still
-- in a pack aged at vanilla's pace and read stale, user, 2026-12-10).
local sausage = { getFullType = function() return "TraditionalPreservationFishMeat.SmokedBloodSausage" end }
function container:getAllEvalRecurse(wanted)
    local found = {}
    for _, item in ipairs({ sausage, plainItem }) do if wanted(item) then table.insert(found, item) end end
    return H.list(found)
end
renamed, keptFoods = {}, {}
handlers.OnRefreshInventoryWindowContainers({ backpacks = { { inventory = container } } }, "end")
check("a smoked sausage is looked at for its keeping too, and not renamed", #keptFoods == 1 and keptFoods[1] == sausage
    and #renamed == 0)
F.keepCrock = realKeep
F.rename = realRename
F.weighForBale = realWeighForBale
F.keepFood = realKeepFood

-- Rinse at Sink
local ui = H.installMenus()
dofile("42/media/lua/shared/TimedActions/TPFMRinse.lua")
local function rinsable(fullType, name)
    local modData = {}
    return { class = "InventoryItem", getFullType = function() return fullType end, getModData = function() return modData end,
        getDisplayName = function() return name or "Walleye (Salt Cured)" end, getTexture = function() return "fish icon" end,
        getActualWeight = function() return 1 end }
end
local sink
local sinkX = 11
local person = {
    getX = function() return 10 end, getY = function() return 10 end, getZ = function() return 0 end,
    isTimedActionInstant = function() return false end,
}
function getSpecificPlayer() return person end
function getCell()
    return { getGridSquare = function(_, x, y)
        if x ~= sinkX or y ~= 10 or not sink then return nil end
        return { getObjects = function() return H.list({ sink }) end }
    end }
end
local function rinseMenu(items, context)
    context = context or H.menu()
    ui.queued = {}
    handlers.OnFillInventoryObjectContextMenu(0, context, items)
    return context
end
local function rinseOption(menu)
    return menu:getOptionFromName("ContextMenu_TraditionalPreservationFishMeat_RinseAtSink")
end
local pressedOne, pressedTwo = rinsable("TraditionalPreservationFishMeat.SaltPressedFish"), rinsable("TraditionalPreservationFishMeat.SaltPressedFish")
local stack = { items = { pressedOne, pressedOne, pressedTwo } }
check("no sink, no option: the Rinse recipe covers carried water", #rinseMenu({ stack }).options == 0)
sink = {
    hasWater = function() return true end, isTaintedWater = function() return false end,
    getFluidAmount = function() return 10 end, getSquare = function() return { getObjects = function() return H.list({ sink }) end } end,
}
check("no Rinse at Sink on a fish that isn't Salt Cured", rinseOption(rinseMenu({ rinsable("TraditionalPreservationFishMeat.SaltDriedFish") }).options[1].subOption) == nil)

-- Vanilla's recipe submenu for the fish already there: the option joins it.
local withSub = H.menu()
local vanillaSub = withSub:getNew()
withSub:addSubMenu(withSub:addOption("Walleye (Salt Cured)"), vanillaSub)
vanillaSub:addOption("Slice")
rinseMenu({ stack }, withSub)
local atSink = rinseOption(vanillaSub)
check("near a sink it goes in the fish's submenu", #withSub.options == 1 and atSink ~= nil)
atSink.onSelect(atSink.target, unpack(atSink.args))
check("and rinses each fish of a stack once, after walking to the sink", #ui.queued == 2 and ui.queued[1].fish == pressedOne
    and ui.queued[2].fish == pressedTwo and ui.queued[1].source == sink and ui.walks == 1)

-- A lone recipe option: turned into the fish's submenu where it stands.
function ISInventoryPaneContextMenu.OnNewCraft() end
local lone = H.menu()
lone:addOption("Eat")
local slice = lone:addOption("Slice", pressedOne, ISInventoryPaneContextMenu.OnNewCraft)
slice.iconTexture = "slice icon"
rinseMenu({ stack }, lone)
local parent = lone.options[2]
check("a lone recipe becomes the fish's submenu in its place", #lone.options == 2 and parent.name == "Walleye (Salt Cured)" and parent.onSelect == nil)
local moved = parent.subOption.options[1]
check("holding the recipe as it was, then Rinse at Sink", moved.name == "Slice" and moved.target == pressedOne
    and moved.onSelect == ISInventoryPaneContextMenu.OnNewCraft and moved.iconTexture == "slice icon" and rinseOption(parent.subOption) ~= nil)

sink.isTaintedWater = function() return true end
check("a sink of tainted water doesn't count", #rinseMenu({ stack }).options == 0)

-- Soak at Sink
dofile("42/media/lua/shared/TimedActions/TPFMSoak.lua")
sink.isTaintedWater = function() return false end
local function soakOption(menu)
    local parent = menu.options[1]
    return parent and parent.subOption and parent.subOption:getOptionFromName("ContextMenu_TraditionalPreservationFishMeat_SoakAtSink")
end
for _, kind in ipairs({ "SaltDriedFish", "Charque" }) do
    check("Soak at Sink on " .. kind .. " near a sink", soakOption(rinseMenu({ rinsable("TraditionalPreservationFishMeat." .. kind) })) ~= nil)
end
-- Stockfish's menu also opens Tie a Bale, which wants the whole player: its row is the same test.
check("and stockfish soaks there too", F.canSoak(rinsable("TraditionalPreservationFishMeat.ColdDriedFish")))
check("no Soak at Sink on a Salt Cured fish", soakOption(rinseMenu({ stack })) == nil)
local driedOne, driedTwo = rinsable("TraditionalPreservationFishMeat.SaltDriedFish"), rinsable("TraditionalPreservationFishMeat.Charque")
local soakAt = soakOption(rinseMenu({ driedOne, driedTwo }))
soakAt.onSelect(soakAt.target, unpack(soakAt.args))
check("and soaks each piece once, after walking to the sink", #ui.queued == 2 and ui.queued[1].piece == driedOne
    and ui.queued[2].piece == driedTwo and ui.queued[1].source == sink)
sink.getFluidAmount = function() return 0.5 end
check("a sink with less than a litre doesn't count", soakOption(rinseMenu({ driedOne })) == nil)
sink.getFluidAmount = function() return 10 end
sinkX = 12
check("a sink two tiles off doesn't count: one tile's reach", soakOption(rinseMenu({ driedOne })) == nil)
sinkX = 11

-- Soak at Sink on the sink's own menu: a row a kind in reach, One (nearest to stale) or All (what the water allows).
sink.getSprite = function() return nil end
local reachItems = {}
ISInventoryPaneContextMenu.getContainers = function()
    return H.list({ { getItems = function() return H.list(reachItems) end } })
end
function getItemNameFromFullType(fullType) return fullType end
local function inReach(fullType, age)
    local item = rinsable(fullType)
    item.isFavorite = function() return false end
    item.getAge = function() return age or 0 end
    item.getOffAge = function() return 100 end
    return item
end
local function sinkMenu()
    local context = H.menu()
    ui.queued = {}
    handlers.OnFillWorldObjectContextMenu(0, context, { sink })
    return context
end
local function kindRow(menu, kind)
    local top = menu:getOptionFromName("ContextMenu_TraditionalPreservationFishMeat_SoakAtSink")
    return top and top.subOption and top.subOption:getOptionFromName("TraditionalPreservationFishMeat." .. kind), top
end
local function pick(option) option.onSelect(option.target, unpack(option.args or {})) end
check("no soakable piece in reach, no row on the sink", #sinkMenu().options == 0)
local young, old, third = inReach("TraditionalPreservationFishMeat.SaltDriedFish", 10),
    inReach("TraditionalPreservationFishMeat.SaltDriedFish", 90), inReach("TraditionalPreservationFishMeat.SaltDriedFish", 50)
local charque, cured = inReach("TraditionalPreservationFishMeat.Charque"), inReach("TraditionalPreservationFishMeat.SaltPressedFish")
reachItems = { young, cured, old, charque, third }
local menu = sinkMenu()
local fishRow, top = kindRow(menu, "SaltDriedFish")
check("soakable pieces in reach: Soak at Sink on the sink, a row a kind, none for Salt Cured fish", top ~= nil
    and fishRow ~= nil and kindRow(menu, "Charque") ~= nil and #top.subOption.options == 2)
local one, all = fishRow.subOption.options[1], fishRow.subOption.options[2]
check("three of a kind: One and All (3)", one.name == "ContextMenu_TraditionalPreservationCore_PiecesOne"
    and all.name == "ContextMenu_TraditionalPreservationCore_PiecesAll")
pick(one)
check("One soaks the piece nearest to going stale", #ui.queued == 1 and ui.queued[1].piece == old and ui.queued[1].source == sink)
ui.queued = {}
pick(all)
check("All soaks the three, oldest first", #ui.queued == 3 and ui.queued[1].piece == old and ui.queued[2].piece == third
    and ui.queued[3].piece == young)
ui.queued = {}
pick(kindRow(sinkMenu(), "Charque"))
check("a kind of one soaks it from its row", #ui.queued == 1 and ui.queued[1].piece == charque)
sink.getFluidAmount = function() return 2.5 end
local short = kindRow(sinkMenu(), "SaltDriedFish")
ui.queued = {}
pick(short.subOption.options[2])
check("All takes as many as the water allows, a litre each", #ui.queued == 2 and ui.queued[1].piece == old)
sink.getFluidAmount = function() return 10 end
sink.isTaintedWater = function() return true end
check("no row on a sink of tainted water", #sinkMenu().options == 0)
sink.isTaintedWater = function() return false end
local floorTile = { getSprite = function() return nil end, getSquare = function() return { getObjects = function() return H.list({ sink }) end } end }
local onFloor = H.menu()
handlers.OnFillWorldObjectContextMenu(0, onFloor, { floorTile })
check("clicking the sink's square (its floor) finds the sink there", onFloor:getOptionFromName("ContextMenu_TraditionalPreservationFishMeat_SoakAtSink") ~= nil)

-- Tie a Bale and Untie Bale
dofile("42/media/lua/shared/TimedActions/TPFMTieBale.lua")
dofile("42/media/lua/shared/TimedActions/TPFMUntieBale.lua")
function getItemNameFromFullType(fullType) return fullType == "Base.Rope" and "Rope" or "Twine" end
local cordItem
local carried = { getFirstEvalRecurse = function(_, fn) return cordItem and fn(cordItem) and cordItem or nil end }
person.getInventory = function() return carried end
local function stockfishItem(weight)
    return { class = "InventoryItem", getFullType = function() return "TraditionalPreservationFishMeat.ColdDriedFish" end,
        getActualWeight = function() return weight end, getDisplayName = function() return "Gutted Walleye (Cold Dried)" end,
        getTexture = function() return "fish icon" end, getModData = function() return {} end }
end
local function tieOption(context)
    local sub = context.options[1] and context.options[1].subOption
    return sub and sub:getOptionFromName("ContextMenu_TraditionalPreservationFishMeat_TieBale")
end
local dried = {}
for i = 1, 60 do dried[i] = stockfishItem(0.2) end
local noCord = rinseMenu({ { items = { dried[1], unpack(dried) } } })
check("no cord, the Tie option says what it needs", tieOption(noCord) ~= nil and tieOption(noCord).notAvailable == true)
cordItem = { getFullType = function() return "Base.Twine" end, getCurrentUses = function() return 3 end,
    getDisplayName = function() return "Twine" end }
local withCord = rinseMenu({ { items = { dried[1], unpack(dried) } } })
local tie = tieOption(withCord)
check("with twine it goes in the fish's submenu", tie ~= nil and not tie.notAvailable)
tie.onSelect(tie.target, unpack(tie.args))
check("and ties the first 10 weight with the twine", #ui.queued == 1 and #ui.queued[1].fish == 50
    and ui.queued[1].cordItem == cordItem and ui.queued[1].cord.key == "twine")
check("no Tie option on salt fish", tieOption(rinseMenu({ rinsable("TraditionalPreservationFishMeat.SaltDriedFish") })) == nil)
local baleData = { cord = "rope" }
local bale = { class = "InventoryItem", getFullType = function() return F.BALE_TYPE end, getModData = function() return baleData end }
local untieMenu = rinseMenu({ bale })
local untie = untieMenu:getOptionFromName("ContextMenu_TraditionalPreservationFishMeat_UntieBale")
check("a bale has Untie Bale", untie ~= nil and untie.toolTip ~= nil)
untie.onSelect(untie.target, unpack(untie.args))
check("which unties it", #ui.queued == 1 and ui.queued[1].bale == bale)

-- The pallet's right-click line
local Tiles = require "TraditionalPreservationFishMeat/Tiles"
local function palletAt(z, place)
    package.loaded["TraditionalPreservationCore/Weather"].placeOf = function() return place end
    return { getSprite = function() return { getName = function() return Tiles.PALLET end } end,
        getSquare = function() return { getZ = function() return z end, getObjects = function() return H.list({}) end } end }
end
local realPlaceOf = package.loaded["TraditionalPreservationCore/Weather"].placeOf
local function palletLine(z, place)
    local context = H.menu()
    handlers.OnFillWorldObjectContextMenu(0, context, { palletAt(z, place) })
    return context.options[1]
end
check("a loft pallet says x2", palletLine(1, "Sheltered").name == "ContextMenu_TraditionalPreservationFishMeat_PalletSpeed")
check("a covered one says it's no faster", palletLine(0, "Covered").name == "ContextMenu_TraditionalPreservationFishMeat_PalletNoSpeed")
check("the line explains the places on hover", palletLine(0, "Sheltered").toolTip.description == "Tooltip_craft_stockfishPalletDesc")
local none = H.menu()
handlers.OnFillWorldObjectContextMenu(0, none, { { getSprite = function() return nil end } })
check("nothing for other objects", #none.options == 0)
package.loaded["TraditionalPreservationCore/Weather"].placeOf = realPlaceOf

check("the Stockfish Pallet has its own loot-window icon, not vanilla's shelves",
    ContainerButtonIcons.stockfishpallet == "media/textures/Container_StockfishPallet.png")
-- A raw piece's keeping forecast: the raw curve at its place's temperature; frozen it keeps; a fridge is vanilla's.
do
    local FluidAgeing = require "TraditionalPreservationCore/FluidAgeing"
    local Weather = require "TraditionalPreservationCore/Weather"
    local steak = { age = 0 }
    function steak:isRotten() return false end
    function steak:isCooked() return false end
    function steak:isBurnt() return false end
    function steak:getOffAge() return 2 end
    function steak:getOffAgeMax() return 4 end
    function steak:getAge() return self.age end
    if not getGameTime then H.installClock(0) end
    if not ModData then H.installModData() end
    local wasInstanceof = instanceof
    instanceof = function() return true end
    local placeTemperature = Weather.placeTemperature
    Weather.placeTemperature = function() return -6 end
    local frozen = F.rawForecast(steak, "Open")
    Weather.placeTemperature = function() return 4 end
    local cold = F.rawForecast(steak, "Basement")
    Weather.placeTemperature = placeTemperature
    check("raw meat at -6 C keeps", frozen.rate == 0 and frozen.rotten == math.huge and frozen.celsius == -6)
    check("at 4 C, fresh 10 days of its 2", math.abs(cold.stale - 10) < 1e-6 and math.abs(cold.rotten - 20) < 1e-6)
    check("in a powered fridge vanilla's own", F.rawForecast(steak, FluidAgeing.FRIDGE).rate == FluidAgeing.vanillaRate(FluidAgeing.FRIDGE))
    instanceof = wasInstanceof
end

H.done()
