-- Checks the debug console (TPFM) loads and its commands run. Run from the mod folder: luajit tests/test_console.lua
local H = dofile((os.getenv("TPCORE") or "../TraditionalPreservationCore") .. "/tests/harness.lua")
local check = H.check
function getItemNameFromFullType(fullType) return (fullType:gsub("^[^.]*%.", "")) end
H.useModPaths()
H.installClock(100)
H.installModData()
H.installEvents()

-- Engine stand-ins
function getClimateManager()
    return {
        isUpdated = function() return true end, getTemperature = function() return 20 end,
        getHumidity = function() return 0.4 end,
        getPrecipitationIntensity = function() return 0 end,
        getPrecipitationIsSnow = function() return false end,
        getWindIntensity = function() return 0.3 end,
        getWindIntensity = function() return 0.3 end,
        getClimateForecaster = function()
            return { getForecast = function() return { getWindPower = function() return { getTotalMean = function() return 0.25 end } end } end }
        end,
    }
end
local player = H.player()
function getPlayer() return player end

dofile("42/media/lua/shared/TraditionalPreservationFishMeat.lua")
AnimalPartsDefinitions = { animals = { sowlandrace = { parts = {} } } }
package.loaded["Definitions/animal/AnimalPartsDefinitions"] = true
dofile("42/media/lua/shared/TraditionalPreservationFishMeatFat.lua")
local F = TraditionalPreservationFishMeat
local TPFM, run = H.checkConsole("42/media/lua/client/TraditionalPreservationFishMeatDev.lua", "TPFM")

check("weather prints the rates and the totals", run("weather"):find("Totals", 1, true) ~= nil)

check("wind starts a log", run("wind"):find("started", 1, true) ~= nil)
H.fire("EveryTenMinutes")
local wind = run("wind")
check("wind prints live and forecast wind", wind:find("dry: 1 samples, mean 0.300", 1, true) ~= nil
    and wind:find("Forecast wind for the same days: mean 0.250", 1, true) ~= nil)

local ledger = F.getLedger()
local open, rawSpoil = ledger.open, ledger.rawSpoil
run("age", 10)
check("age adds drying hours", ledger.open == open + 10 and ledger.cold ~= nil)
run("spoil")
check("spoil adds a day of spoiling weather", ledger.rawSpoil == rawSpoil + 24)
local covered, heat, warmCure = ledger.covered, ledger.heat, ledger.warmCure
run("age", 10)
run("heat", 5)
run("warmCure", 24)
local under, hotOnly, cellar = ledger.underCure, ledger.hotOnlyUnder or 0, ledger.dryCureBasement
run("age", 100)
check("age spoils Corned meat in a Smokehouse as a 12 C shed would", math.abs(ledger.underCure - under - 100 * F.underCureRate(12)) < 1e-9
    and ledger.dryCure ~= nil)
-- B4 (2026-11-14): poultry and rabbit waiting for their cook too, by their own rate; every place's dry curing.
check("and poultry and rabbit by theirs, and dry curing in every place", math.abs(ledger.hotOnlyUnder - hotOnly - 100 * F.hotOnlyUnderRate(12)) < 1e-9
    and math.abs(ledger.dryCureBasement - cellar - 100) < 1e-9)
covered = ledger.covered - 10
check("age feeds covered frames, heat and warmCure their totals", ledger.covered == covered + 10 and ledger.heat == heat + 5 and ledger.warmCure == warmCure + 36)
ledger.wetness = 3
run("dry")
check("dry clears the wetness", ledger.wetness == 0)

check("fish with no name lists the fish", run("fish"):find("Fish: ", 1, true) ~= nil and #player.given == 0)
run("fish", "Walleye", 2)
check("fish gives whole fish from Base", #player.given == 2 and player.given[1] == "Base.Walleye")
run("give", "head", 2)
run("give", "stock")
run("give", "salt")
check("give with no name lists the things", run("give"):find("fatPot", 1, true) ~= nil and #player.given == 6)
check("heads, stock and salt land in the inventory", #player.given == 6
    and player.given[3] == "TraditionalPreservationFishMeat.FishHead"
    and player.given[5] == "TraditionalPreservationFishMeat.PotOfFishHeadStock" and player.given[6] == "Base.Salt")

run("give", "fat", 2)
check("fat gives each raw fat once", #player.given == 12 and player.given[7] == "TraditionalPreservationFishMeat.BeefSuet"
    and player.given[9] == "TraditionalPreservationFishMeat.PorkFat" and player.given[11] == "TraditionalPreservationFishMeat.MuttonFat")
check("fatRows says there are none before a world starts", run("fatRows"):find("sowlandrace: no row", 1, true) ~= nil)
F.applyFatRows(true)
local fatRows = run("fatRows")
check("fatRows prints each animal's row, and the ones vanilla lacks", fatRows:find("sowlandrace: TraditionalPreservationFishMeat.PorkFat 3-4", 1, true) ~= nil
    and fatRows:find("cowangus: not in vanilla's table", 1, true) ~= nil)

local stamped = {}
player:getInventory().AddItem = function(_, fullType)
    table.insert(player.given, fullType)
    local modData, fish = {}, { fullType = fullType }
    function fish:getModData() return modData end
    function fish:getFullType() return self.fullType end
    function fish:getAge() return 3 end
    function fish:getModelIndex() return -1 end
    function fish:getDisplayName() return self.name or "" end
    function fish:setName(name) self.name = name end
    function fish:setCustomName() end
    function fish:setTooltip(tooltip) self.tooltip = tooltip end
    function fish:setCooked(cooked) self.cooked = cooked end
    function fish:setBurnt(burnt) self.burnt = burnt end
    table.insert(stamped, fish)
    return fish
end
local pots = #stamped
run("give", "fatPot")
run("give", "fatPot", 1, "burnt")
check("fatPot gives a cooked pot, or a burnt one", #stamped == pots + 2 and stamped[pots + 1].cooked and not stamped[pots + 1].burnt
    and stamped[pots + 2].burnt and stamped[pots + 1].fullType == "TraditionalPreservationFishMeat.PotOfPorkFat")
stamped = {}
H.installGetText()
run("fish", "Walleye", 2, "stockfish")
check("stockfish gives young stockfish", #stamped == 2 and stamped[1].fullType == "TraditionalPreservationFishMeat.ColdDriedFish"
    and stamped[1]:getModData().matureAge == 3 and stamped[1].name == "Walleye Stockfish")
check("meat with no name lists the cuts and the stages", run("meat"):find("LegOfPork", 1, true) ~= nil and run("meat"):find("dryCured", 1, true) ~= nil
    and run("meat"):find("charque", 1, true) ~= nil and run("meat"):find("hotSmoked", 1, true) ~= nil)
check("fish lists its stages, the dried and smoked ones too", run("fish"):find("\"dried\", \"hotSmoked\", \"coldSmoked\"", 1, true) ~= nil)
local before = #player.given
run("meat", "all", 2)
check("meat gives each cut", #player.given == before + 2 * #F.MEAT_CUTS and player.given[before + 1] == "Base.Beef")
before = #player.given
check("kit with no kind lists them", run("kit"):find("TPFM.kit(\"potted\")", 1, true) ~= nil and #player.given == before)
check("the flue kit is TP Core's now", run("kit"):find("TPFM.kit(\"flue\")", 1, true) == nil)
local listed = run("kit")
check("the kits are listed in name order (2026-11-14)", listed:find("\"blood\"", 1, true) < listed:find("\"potted\"", 1, true)
    and listed:find("\"potted\"", 1, true) < listed:find("\"poultry\"", 1, true) and listed:find("\"poultry\"", 1, true) < listed:find("\"sausage\"", 1, true))
before = #player.given
local ran, err = pcall(run, "kit", "potted")
check("a kit of items gives them", ran and #player.given > before)
-- The sausage kit (as blood's) has a give table: its list is given, then its GIVES (which need the sausage file, not
-- loaded here); before the fix TPFM.kit called the table and gave nothing (bug since 0.4.72).
before = #player.given
ran, err = pcall(run, "kit", "sausage")
check("a kit with a give table gives its list and goes on to its GIVES, not calling the table",
    #player.given > before and player.given[before + 1] == "Base.Pork" and (ran or not tostring(err):find("call field 'give'", 1, true)))
function getCell() return { getGridSquare = function() return nil end } end
check("pallet says when there is none near", run("pallet"):find("No Stockfish Pallet", 1, true) ~= nil)
check("smoke says when no Smokehouse is near", run("smoke"):find("No Smokehouse", 1, true) ~= nil)

-- frost: the racks' hard frost, and a carried Steak's age given back (its first look starts its record, in the open).
local steak = { modData = {}, age = 2 }
function steak:getFullType() return "Base.Steak" end
function steak:getModData() return self.modData end
function steak:getAge() return self.age end
function steak:setAge(age) self.age = age end
function steak:isCooked() return false end
function steak:isBurnt() return false end
function steak:getOutermostContainer() return nil end
function steak:getWorldItem() return nil end
player:getInventory().getAllEvalRecurse = function(_, wanted) return H.list(wanted(steak) and { steak } or {}) end
local hardFrost = ledger.hardFrost
local frosted = run("frost", 12)
check("frost adds hard frost and keeps a carried Steak 12 hours", ledger.hardFrost == hardFrost + 12
    and frosted:find("Gave 1 loose raw piece", 1, true) ~= nil and H.near(steak.age, 1.5) and H.near(F.frozenHours(steak), 12))

H.done()
