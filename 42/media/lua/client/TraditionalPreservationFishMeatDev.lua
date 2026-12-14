-- Traditional Preservation (Fish & Meat): commands for the debug Lua console, loaded only in debug mode.
-- Type TPFM.help() in the console for the list. See DEVHELP.md in the mod folder.
if not isDebugEnabled() then return end

local F = TraditionalPreservationFishMeat
local Weather = require "TraditionalPreservationCore/Weather"
local FluidAgeing = require "TraditionalPreservationCore/FluidAgeing"
local Season = require "TraditionalPreservationCore/Season"
local Smokehouse = require "TraditionalPreservationCore/Smokehouse"
local PlaceKeepingUI = require "TraditionalPreservationCore/PlaceKeepingUI"
TPFM = {}

local function say(text) print("[TPFM] " .. text) end

local function give(fullType, count)
    local inventory = getPlayer():getInventory()
    local items = {}
    for _ = 1, count or 1 do table.insert(items, inventory:AddItem(fullType)) end
    return items
end

function TPFM.help()
    say("TPFM.fishing()             fishing by season: the air here, the season temperature and the bite factor it gives now (vanilla's by the air beside it)")
    say("TPFM.weather()             the drying weather now: temperature, season, wetness, rates, spoilage and totals")
    say("TPFM.here()                which place you're standing in: Open, Covered (a roof, no room), Sheltered (a shut room), AiredRoom (a window open) or Basement")
    say("TPFM.wind()                start a log of live wind every 10 minutes; again to print it beside the forecast")
    say("TPFM.age(hours)            give every hanging piece this many hours of perfect drying weather (Corned meat in a Smokehouse spoils with it)")
    say("TPFM.spoil(hours)          add this many hours of spoiling weather, to test rotting pieces")
    say("TPFM.underSalt(hours)      add this many hours of a 10 C shed (default 168) for Corned meat hanging in a Smokehouse, a room or under a roof")
    say("TPFM.frost(hours)          add this many hours of hard frost, to test early frost on fresh gutted fish; and give the loose raw meat and fish on you or within 4 tiles that many hours of frost (their age given back, as frost keeps them)")
    say("TPFM.heat(hours)           add this many hours of hot sun, to test it on fresh open salt fish")
    say("TPFM.warmCure(hours)       add this many hours of a warm cure at 25 C, to test a warm cure spoiling a running tub")
    say("TPFM.longCure(hours)       add this many hours of a 15 C season (default 168) to a running Country Cure, which wants 10 C or less")
    say("TPFM.dry()                 clear the wetness, so open and cold frames start drying again at once")
    say("TPFM.mature(days)          age the stockfish and dry cured meat you carry by this many days, to test maturing and ageing")
    say("TPFM.food()                the cured fish and meat you carry: hunger, unhappiness, boredom, thirst, age against its days, ageing, hours frozen")
    say("TPFM.fish(name, n, weight, stage) spawn n fish, e.g. TPFM.fish(\"Walleye\", 2, 4); stage \"cured\", \"dried\", \"hotSmoked\", \"coldSmoked\" or \"stockfish\" (it may take weight's place); TPFM.fish() lists the names, \"all\" gives each")
    say("TPFM.meat(name, n, stage)  spawn n of a cut, e.g. TPFM.meat(\"Steak\", 2) or TPFM.meat(\"all\", 1, \"corned\"); stage \"corned\", \"country\", \"charque\", \"hotSmoked\" or \"dryCured\" (chicken, turkey and rabbit: corned and hotSmoked only); TPFM.meat() lists the names")
    say("TPFM.give(name, n, option) spawn n of: head, stock, salt, fat, fatPot (option \"burnt\" or \"raw\"), crock (full, four Steaks in Lard), blood (a Bucket of 4 L; option \"cured\" or \"spoiled\"), casings, saltedCasings, blackPudding, bloodSausage (boiled; option \"stale\"), smokedBloodSausage, freshSausage (raw; option \"seasoned\" or \"stale\"), smokedSausage (option \"seasoned\"). TPFM.give() lists them")
    say("TPFM.kit(kind)             the things a test needs: \"tub\" (the Salting Tub), \"potted\" (Potted Meat), \"stock\", \"poultry\" (hot smoked poultry), \"blood\" (black pudding, blood sausage, smoked blood sausage) or \"sausage\" (Smoked Sausage) or \"rack\" (salt fish at every rack's size, a gutted fish, corned and country meat); the Smokehouse's and the flue's are TP Core's (TPC.kit). TPFM.kit() lists the kinds")
    say("TPFM.animals()             live animals and carcasses within 6 tiles: weight, and the blood each gives (3.5 cl a kg)")
    say("TPFM.blood(hours)          the blood you carry: state, age, hours left at 20 C, place; with hours, ages it that much first")
    say("TPFM.pallet()              the Stockfish Pallet near you: its place, ripening speed, stack and fish")
    say("TPFM.rain(hours)           add this many hours of rain and wet the open frames, to test rain on open charque")
    say("TPFM.fatRows()             the fat each vanilla animal's butchering table gives now")
    say("TPFM.crocks()              each Crock of Potted Meat on you or within 4 tiles: place, keeping rate, days left")
    say("TPFM.keep(days)            age those crocks by this many days at their place's rate now")
    say("TPFM.kept()                each dried, smoked or cured food kept by place on you or within 4 tiles: place, rate, days left")
    say("TPFM.keepKept(days)        age those foods by this many days at their place's rate now")
    say("TPFM.smoke()               the joined Stone Hearth's fire record and each piece's hot and smoke hours, Smokehouses within 3 tiles")
    say("TPFM.stoke(hours)          add stoked hours to the running session of those joined Stone Hearths (stoke it first)")
    say("TPFM.bank(hours)           add banked hours (default 6) to those joined Stone Hearths: smoke, but only on a day of 15 C or less")
    say("TPFM.addSmoke(hours)       add hours of smoke (default 60) straight to the pieces in those Smokehouses, whatever the weather")
    say("TPFM.tubCure(hours)        add this many hours of full-speed cure (default 24) to every running Salting Tub, wherever it stands")
    say("TPFM.rackHang()            hang what you carry that the nearest Drying Frame, Hanging Beam or Gantry (3 tiles) takes, at once (no walking, no action); prints each refusal")
    say("TPFM.rackInfo()            open Rack Info on that rack (brings it up to now)")
    say("The Salting Tub cures on its own totals, so TPFM.age doesn't speed it up: TPFM.tubCure does.")
end

-- Fishing by season (TraditionalPreservationFishMeatFishing.lua): the season, vanilla's air factor and the one used now.
function TPFM.fishing()
    local F = TraditionalPreservationFishMeat
    local player = getPlayer()
    local data = Fishing and Fishing.Utils and Fishing.Utils.getTemperatureParams(player)
    if not data then return say("No fishing rules loaded.") end
    local season = data.seasonTemperature
    say(string.format("Air here %.1f C, season %s: bite factor %.2f now (%s; vanilla's by the air alone would be %.2f)",
        data.temperature, season and string.format("%.1f C", season) or "not yet", data.coeff,
        F.fishingBySeason() and "by the season" or "the sandbox has it off",
        data.temperature >= 15 and data.temperature < 30 and 1 or data.temperature >= 0 and data.temperature < 40 and 0.75 or data.temperature > -10 and 0.5 or 0.25))
    say("By season: 0 C and below 0.2, 3 C 0.3, 8 C 0.6, 14 C and up 1.0 (May to Sep full, Apr and Oct about half, Nov to Feb a fifth)")
end

function TPFM.weather()
    local ledger = F.getLedger()
    local function n(number) return number and string.format("%.2f", number) or "-" end
    say("Temperature now " .. n(ledger.temperature) .. " C, season (10-day average) " .. n(ledger.seasonTemperature)
        .. " C, humidity " .. n(ledger.seasonHumidity) .. ", wetness " .. n(ledger.wetness) .. " (cold frames " .. n(ledger.coldWetness) .. ")"
        .. ", wind " .. n(ledger.wind))
    say("Drying speed now: open " .. n(ledger.openRate) .. ", covered " .. n(ledger.coveredRate) .. ", indoors " .. n(ledger.shelteredRate)
        .. ", cold " .. n(ledger.coldRate) .. ", cold covered " .. n(ledger.coldCoveredRate)
        .. ", charque " .. n(ledger.charqueRate) .. ", charque covered " .. n(ledger.charqueCoveredRate) .. ", charque indoors " .. n(ledger.charqueShelteredRate)
        .. "; Smokehouse banked " .. n(ledger.bankedRate) .. ", stoked " .. n(ledger.stokedRate)
        .. ", charque banked " .. n(ledger.charqueBankedRate) .. ", charque stoked " .. n(ledger.charqueStokedRate))
    say("Basement (" .. n(Weather.placeTemperature(ledger, "Basement")) .. " C): salt fish " .. n(ledger.basementShelteredRate)
        .. ", charque " .. n(ledger.charqueBasementRate) .. ", dry cure " .. n(ledger.dryCureBasementRate)
        .. "; a tub there: warm cure " .. tostring(ledger.warmCureBasementOn == true) .. ", long cure " .. tostring(ledger.longCureBasementOn == true))
    say("Aired room (" .. n(Weather.placeTemperature(ledger, "AiredRoom")) .. " C): salt fish " .. n(ledger.airedRate)
        .. ", charque " .. n(ledger.charqueAiredRate) .. ", dry cure " .. n(ledger.dryCureAiredRate) .. ", cold " .. n(ledger.coldAiredRate)
        .. "; a tub there: warm cure " .. tostring(ledger.warmCureAiredOn == true) .. ", long cure " .. tostring(ledger.longCureAiredOn == true))
    say("Shut room (" .. n(Weather.placeTemperature(ledger, "Sheltered")) .. " C): nothing dries by air"
        .. "; a tub there: warm cure " .. tostring(ledger.warmCureRoomOn == true) .. ", long cure " .. tostring(ledger.longCureRoomOn == true))
    say("Under a roof (" .. n(Weather.placeTemperature(ledger, "Covered")) .. " C): dry cure " .. n(ledger.dryCureCoveredRate)
        .. "; a tub in the open air (the day's): warm cure " .. tostring(ledger.warmCureOpenOn == true) .. ", long cure "
        .. tostring(ledger.longCureOpenOn == true) .. "; the Smokehouse's indoors figures above go by the hour's temperature")
    say("Spoiling now: unsalted " .. tostring(ledger.rawSpoilOn == true) .. ", salted " .. tostring(ledger.saltSpoilOn == true)
        .. ", warm cure " .. tostring(ledger.warmCureOn == true) .. ", hot sun " .. tostring((ledger.temperature or 0) > F.HEAT_ABOVE))
    say("Totals (hours at full speed): open " .. n(ledger.open) .. ", covered " .. n(ledger.covered) .. ", indoors " .. n(ledger.sheltered)
        .. ", cold " .. n(ledger.cold) .. ", cold covered " .. n(ledger.coldCovered)
        .. ", raw spoil " .. n(ledger.rawSpoil) .. ", salt spoil " .. n(ledger.saltSpoil)
        .. ", hard frost " .. n(ledger.hardFrost) .. ", cold fish wet " .. n(ledger.coldWet) .. ", warm cure " .. n(ledger.warmCure)
        .. ", hot sun " .. n(ledger.heat) .. ", charque " .. n(ledger.charque) .. ", charque covered " .. n(ledger.charqueCovered)
        .. ", charque indoors " .. n(ledger.charqueSheltered) .. ", rain " .. n(ledger.charqueRain)
        .. ", Smokehouse banked " .. n(ledger.smokeBanked) .. ", stoked " .. n(ledger.smokeStoked)
        .. ", charque banked " .. n(ledger.charqueBanked) .. ", charque stoked " .. n(ledger.charqueStoked))
    say(string.format("A piece needs %d hours at full rate to salt dry, %d to cold dry and %d to dry as charque.", F.DRY_HOURS, F.COLD_DRY_HOURS, F.CHARQUE_HOURS))
end

-- Wind probe for the cold-drying wind curve: live wind every 10 minutes against the day's forecast.
local windLog
function TPFM.here()
    say("You're in: " .. tostring(Weather.placeOf(getPlayer())))
end

local function sampleWind()
    local climate = getClimateManager()
    local forecast = climate:getClimateForecaster():getForecast()
    local wet = climate:getPrecipitationIntensity() > 0
    local s = windLog[wet and "wet" or "dry"]
    local wind = climate:getWindIntensity()
    s.n, s.sum, s.min, s.max = s.n + 1, s.sum + wind, math.min(s.min, wind), math.max(s.max, wind)
    windLog.forecast = windLog.forecast + (forecast and forecast:getWindPower():getTotalMean() or 0)
end

function TPFM.wind()
    local function line(name, s)
        if s.n == 0 then return say(name .. ": no samples") end
        say(string.format("%s: %d samples, mean %.3f, min %.3f, max %.3f", name, s.n, s.sum / s.n, s.min, s.max))
    end
    if not windLog then
        local function empty() return { n = 0, sum = 0, min = 1, max = 0 } end
        windLog = { dry = empty(), wet = empty(), forecast = 0 }
        Events.EveryTenMinutes.Add(sampleWind)
        return say("Wind log started: live wind every 10 minutes. TPFM.wind() again prints it and stops.")
    end
    Events.EveryTenMinutes.Remove(sampleWind)
    line("Live wind, dry", windLog.dry)
    line("Live wind, rain or snow", windLog.wet)
    local n = windLog.dry.n + windLog.wet.n
    if n > 0 then say(string.format("Forecast wind for the same days: mean %.3f", windLog.forecast / n)) end
    windLog = nil
end

-- Adds hours to every total of the families named, at every place (F.TOTALS), each hour worth amount.
local function addToTotals(ledger, families, amount)
    for _, family in ipairs(families) do
        for _, key in ipairs(F.FAMILY_KEYS[family]) do ledger[key] = (ledger[key] or 0) + amount end
    end
end

function TPFM.age(hours)
    hours = hours or 24
    local ledger = F.getLedger()
    addToTotals(ledger, { "dry", "charque", "cure", "cold" }, hours)
    for _, key in ipairs({ "smokeBanked", "smokeStoked", "charqueBanked", "charqueStoked", "dryCureBanked", "dryCureStoked" }) do
        ledger[key] = (ledger[key] or 0) + hours
    end
    -- Perfect dry-curing weather is a shed at 12 C: Corned meat hanging there spoils as it would, and poultry and
    -- rabbit waiting for their cook by their own rate.
    local under = hours * F.underCureRate(F.DRY_CURE_FULL_HEAT)
    addToTotals(ledger, { "under" }, under)
    ledger.underCureBanked, ledger.underCureStoked = ledger.underCureBanked + under, ledger.underCureStoked + under
    local hotOnly = hours * F.hotOnlyUnderRate(F.DRY_CURE_FULL_HEAT)
    for _, key in ipairs({ "hotOnlyUnder", "hotOnlyUnderBanked", "hotOnlyUnderStoked" }) do ledger[key] = (ledger[key] or 0) + hotOnly end
    say(string.format("Added %.0f hours of perfect drying weather. Pieces update within a few seconds. Corned meat in a Smokehouse spoiled %.0f%% (a 12 C shed), poultry and rabbit %.0f%%.", hours, under * 100, hotOnly * 100))
end

function TPFM.spoil(hours)
    hours = hours or 24
    local ledger = F.getLedger()
    addToTotals(ledger, { "rawSpoil", "saltSpoil" }, hours)
    say(string.format("Added %.0f hours of spoiling weather. A fresh gutted fish rots after %d.", hours, F.RAW_SPOIL_HOURS))
end

-- Hours of a 10 C shed for under-salted (Corned) meat hanging in a Smokehouse, a room or under a roof: rotten after
-- F.UNDER_CURE_HOURS.
function TPFM.underSalt(hours)
    hours = hours or 168
    local ledger = F.getLedger()
    local share = hours / F.UNDER_CURE_HOURS
    ledger.underCure, ledger.underCureBanked, ledger.underCureStoked = ledger.underCure + share, ledger.underCureBanked + share, ledger.underCureStoked + share
    ledger.underCureRoom, ledger.underCureCovered = (ledger.underCureRoom or 0) + share, (ledger.underCureCovered or 0) + share
    say(string.format("Added %.0f hours at 10 C for Corned meat in the Smokehouse, a room or under a roof. It rots after %.0f.", hours, F.UNDER_CURE_HOURS))
end

function TPFM.frost(hours)
    hours = hours or 24
    local ledger = F.getLedger()
    ledger.hardFrost = ledger.hardFrost + hours
    say(string.format("Added %.0f hours of hard frost. A fresh gutted fish loses %.0f%% of its keeping per %d hours, at most %.0f%%.",
        hours, F.FREEZE_DAMAGE * 100, F.FREEZE_DAMAGE_HOURS, F.DAMAGE_CAP * 100))
    -- Loose raw pieces: brought up to now, then the hours of frost given back off their age as a look would.
    local pieces, kept = PlaceKeepingUI.near(F.frostKeptTypes()), 0
    for _, item in ipairs(pieces) do
        local record = F.keepFrozen(item)
        if record then
            record.age = record.age + hours
            if F.frostKeepsMeat() then F.giveFrostBack(item, hours, 0) end
            record.itemAge = item:getAge()
            kept = kept + 1
        end
    end
    say(string.format("Gave %d loose raw piece(s) of meat and fish %.0f hours of frost%s.", kept, hours,
        F.frostKeepsMeat() and "" or " (Frost keeps meat is off in the sandbox: their age stays)"))
end

function TPFM.heat(hours)
    hours = hours or 24
    local ledger = F.getLedger()
    ledger.heat = ledger.heat + hours
    say(string.format("Added %.0f hours of hot sun. A fresh open salt fish loses %.0f%% of its keeping per %d hours, at most %.0f%%.",
        hours, F.HEAT_DAMAGE * 100, F.HEAT_DAMAGE_HOURS, F.DAMAGE_CAP * 100))
end

-- Rain on an open charque frame takes back CHARQUE_REWET of its progress each CHARQUE_RAIN_HOURS, and leaves it wet.
function TPFM.rain(hours)
    hours = hours or F.CHARQUE_RAIN_HOURS
    local ledger = F.getLedger()
    ledger.charqueRain = ledger.charqueRain + hours
    ledger.wetness = 1
    say(string.format("Added %.0f hours of rain: open charque keeps %.0f%% of its progress, and waits for the frame to dry off (TPFM.dry()).",
        hours, (1 - F.CHARQUE_REWET) ^ (hours / F.CHARQUE_RAIN_HOURS) * 100))
end

-- At 25 C a warm cure runs at 1.5 times its 20 C rate.
function TPFM.warmCure(hours)
    hours = hours or 24
    local ledger = F.getLedger()
    ledger.warmCure = ledger.warmCure + hours * 1.5
    ledger.warmCureRoom = (ledger.warmCureRoom or 0) + hours * 1.5
    ledger.warmCureOpen = (ledger.warmCureOpen or 0) + hours * 1.5
    say(string.format("Added %.0f hours of a warm cure at 25 C: about %.0f%% off a batch in a tub above ground or in a room (a basement or loft tub goes by its own).",
        hours, hours * 1.5 * F.WARM_CURE_SHARE / F.RAW_SPOIL_HOURS * 100))
end

-- Hours of cure at full speed for every running tub, at every place (the ledger's tubCure totals).
function TPFM.tubCure(hours)
    hours = hours or 24
    local ledger = F.getLedger()
    for _, key in ipairs(F.FAMILY_KEYS.tubCure) do ledger[key] = (ledger[key] or 0) + hours end
    say(string.format("Added %.0f hours of cure to every running Salting Tub: a fish batch takes 24 to 48, Corn 24 to 48, Country Cure 240 or 504. Look at the tub to bring it up to date.", hours))
end

-- Ripeness runs on the fish's own food clock, so this ages the fish themselves.
-- Hours of a 15 C season for a running Country Cure: a leg's 504 hours of it are a rotten batch.
function TPFM.longCure(hours)
    hours = hours or 168
    local ledger = F.getLedger()
    ledger.longCureSpoil = (ledger.longCureSpoil or 0) + hours / F.LONG_CURE_ROT_HOURS
    ledger.longCureRoom = (ledger.longCureRoom or 0) + hours / F.LONG_CURE_ROT_HOURS
    ledger.longCureOpen = (ledger.longCureOpen or 0) + hours / F.LONG_CURE_ROT_HOURS
    say(string.format("Added %.0f hours of a 15 C season to running Country Cures above ground and in a room: %.0f%% spoiled (a basement or loft tub goes by its own).", hours, hours / F.LONG_CURE_ROT_HOURS * 100))
end

function TPFM.mature(days)
    days = days or 10
    local fish = getPlayer():getInventory():getAllTypeRecurse(F.COLD_DRIED)
    for i = 0, fish:size() - 1 do
        local item = fish:get(i)
        F.setFoodAge(item, item:getAge() + days)
        F.rename(item)
    end
    say(string.format("Aged %d Cold Dried fish by %d days. Ripe after %d.", fish:size(), days, F.MATURE_DAYS))
    local meat = 0
    for _, fullType in ipairs({ F.DRY_CURED, F.COUNTRY_HAM }) do
        local items = getPlayer():getInventory():getAllTypeRecurse(fullType)
        for i = 0, items:size() - 1 do
            local item = items:get(i)
            F.setFoodAge(item, item:getAge() + days)
            F.rename(item)
        end
        meat = meat + items:size()
    end
    say(string.format("Aged %d dry cured pieces by %d days. A cut is Aged after %d, a Country Ham after %d.", meat, days, F.AGE_CUT_DAYS, F.AGE_HAM_DAYS))
end

-- The numbers the game's tooltip rounds or hides, for every stage item in the main inventory.
function TPFM.food()
    local inventory = getPlayer():getInventory()
    local count = 0
    for fullType in pairs(F.STAGES) do
        local items = inventory:getAllTypeRecurse(fullType)
        for i = 0, items:size() - 1 do
            local item = items:get(i)
            local ageing = F.ageDays(item) and string.format(", aged %.0f%%", F.agedness(item) * 100) or ""
            local frozen = F.frozenHours(item)
            local frost = frozen and string.format(", frozen %.1f h in all", frozen) or ""
            say(string.format("%s: hunger %.1f, unhappiness %.1f, boredom %.1f, thirst %.1f, weight %.2f, age %.1f of %d / %d days%s%s",
                item:getDisplayName(), item:getHungChange() * 100, item:getUnhappyChange(), item:getBoredomChange(),
                item:getThirstChange() * 100, item:getActualWeight(), item:getAge(), item:getOffAge(), item:getOffAgeMax(), ageing, frost))
            count = count + 1
        end
    end
    if count == 0 then say("No cured fish or meat on you.") end
end

function TPFM.dry()
    local ledger = F.getLedger()
    ledger.wetness, ledger.coldWetness = 0, 0
    say("Wetness cleared.")
end

-- Scales a spawned fish to a weight, its food with it, as a caught fish's is.
local function setWeight(fish, weight)
    if not weight or fish:getActualWeight() <= 0 then return end
    local scale = weight / fish:getActualWeight()
    fish:setCalories(fish:getCalories() * scale)
    fish:setProteins(fish:getProteins() * scale)
    fish:setLipids(fish:getLipids() * scale)
    fish:setCarbohydrates(fish:getCarbohydrates() * scale)
    fish:setBaseHunger(fish:getBaseHunger() * scale)
    fish:setHungChange(fish:getHungChange() * scale)
    fish:setActualWeight(weight)
    fish:setWeight(weight)
    fish:setCustomWeight(true)
end

local function shortName(fullType)
    return (fullType:gsub("^.*%.", ""))
end

-- The full types a spawn command's name stands for: one of the list by its short name, or all of it.
local function named(fullTypes, name)
    if name == "all" then return fullTypes end
    for _, fullType in ipairs(fullTypes) do
        if shortName(fullType) == name then return { fullType } end
    end
    return nil
end

local function listNames(label, fullTypes, stages)
    local names = {}
    for _, fullType in ipairs(fullTypes) do table.insert(names, shortName(fullType)) end
    say(label .. ": " .. table.concat(names, ", ") .. ", or \"all\". Stages: " .. stages)
end

-- A fish cured as the tub would: "Walleye (Salt Cured)", gutted first if it is big enough to have guts.
local function curedFish(fullType, weight)
    local raw, cured = instanceItem(fullType), instanceItem(F.PRESSED_FISH)
    setWeight(raw, weight)
    if F.hasGuts(raw) then
        local gutted = instanceItem(F.GUTTED_FISH)
        F.carry(raw, gutted)
        raw = gutted
    end
    F.carry(raw, cured)
    return cured
end

-- A fish as a stage gives it: whole, "cured", then as the stations give a cured one with nothing spoiled: "dried"
-- (Salt Dried), "hotSmoked", "coldSmoked"; or "stockfish" (young, fresh off the frame).
local FISH_STAGES = {
    cured = function(inventory, fullType, weight) inventory:AddItem(curedFish(fullType, weight)) end,
    dried = function(inventory, fullType, weight)
        local dried = instanceItem(F.SALT_DRIED)
        F.carry(curedFish(fullType, weight), dried)
        inventory:AddItem(dried)
    end,
    hotSmoked = function(inventory, fullType, weight)
        inventory:AddItem(F.smokedItem(curedFish(fullType, weight), {}, F.HOT_FISH, F.HOT_MEAT))
    end,
    coldSmoked = function(inventory, fullType, weight)
        inventory:AddItem(F.smokedItem(curedFish(fullType, weight), {}, F.COLD_FISH_OUT, F.DRY_CURED))
    end,
    stockfish = function(inventory, fullType)
        local fish = inventory:AddItem(F.COLD_DRIED)
        fish:getModData().fishName = shortName(fullType)
        fish:getModData().matureAge = fish:getAge()
        F.rename(fish)
    end,
}

-- The third argument may be the stage, for a fish at its own weight: TPFM.fish("Walleye", 3, "cured").
function TPFM.fish(name, count, weight, stage)
    if type(weight) == "string" then weight, stage = nil, weight end
    local types = name and named(F.FISH_ICONS, name)
    if not types or stage and not FISH_STAGES[stage] then return listNames("Fish", F.FISH_ICONS, "\"cured\", \"dried\", \"hotSmoked\", \"coldSmoked\", \"stockfish\"") end
    local inventory = getPlayer():getInventory()
    for _, fullType in ipairs(types) do
        for _ = 1, count or 1 do
            if stage then
                FISH_STAGES[stage](inventory, fullType, weight)
            else
                setWeight(inventory:AddItem(fullType), weight)
            end
        end
    end
    say(string.format("Gave %d %s%s%s.", count or 1, name == "all" and "of each fish" or name,
        weight and (" at weight " .. weight) or "", stage and (", " .. stage) or ""))
end

-- A cut as a stage gives it: raw, "corned" (the short cure: "Steak (Corned)"), "country" (the long cure: "Steak
-- (Country Cured)"), "charque" (a Corned cut dried on a frame; no pork, which never hangs in the open), "hotSmoked"
-- (a Corned cut from a stoked Smokehouse; pork comes out as vanilla's Ham) or "dryCured" (as the Smokehouse gives it
-- after the long cure and its smoke, young: "Beef (Cold Smoked)"). Poultry and rabbit take "corned" and
-- "hotSmoked" only, as in the game.
local function curedCut(cut, long)
    local cured = instanceItem(F.CURED_MEAT)
    cured:getModData().longCure = long or nil
    F.carry(instanceItem(cut), cured)
    if F.isHotOnly(cured) then
        cured:setOffAge(F.HOT_ONLY_DAYS[1])
        cured:setOffAgeMax(F.HOT_ONLY_DAYS[2])
    end
    return cured
end

local function hotOnlyCut(cut)
    return F.isHotOnly({ getFullType = function() return cut end })
end

local MEAT_SPAWNS = {
    -- The short cure refuses a leg, so there is no Leg of Pork (Corned).
    corned = function(inventory, cut) if cut ~= F.LEG_OF_PORK then inventory:AddItem(curedCut(cut, false)) end end,
    country = function(inventory, cut) if not hotOnlyCut(cut) then inventory:AddItem(curedCut(cut, true)) end end,
    charque = function(inventory, cut)
        local corned = curedCut(cut, false)
        if F.isPork(corned) or F.isHotOnly(corned) then return end
        local charque = instanceItem(F.CHARQUE)
        F.carry(corned, charque)
        inventory:AddItem(charque)
    end,
    -- A leg never hot smokes.
    hotSmoked = function(inventory, cut)
        if cut ~= F.LEG_OF_PORK then inventory:AddItem(F.smokedItem(curedCut(cut, false), {}, F.HOT_FISH, F.HOT_MEAT)) end
    end,
    dryCured = function(inventory, cut)
        if hotOnlyCut(cut) then return end
        inventory:AddItem(F.smokedItem(curedCut(cut, true), {}, F.COLD_FISH_OUT, F.DRY_CURED, false))
    end,
}

function TPFM.meat(name, count, stage)
    local types = name and named(F.MEAT_CUTS, name)
    if not types or stage and not MEAT_SPAWNS[stage] then
        return listNames("Meat", F.MEAT_CUTS, "\"corned\", \"country\", \"charque\", \"hotSmoked\", \"dryCured\" (poultry and rabbit: corned and hotSmoked only)")
    end
    local inventory = getPlayer():getInventory()
    for _, cut in ipairs(types) do
        for _ = 1, count or 1 do
            if not stage then inventory:AddItem(cut) else MEAT_SPAWNS[stage](inventory, cut) end
        end
    end
    say(string.format("Gave %d %s%s.", count or 1, name == "all" and "of each cut" or name, stage and (", " .. stage) or ""))
end

-- The other things a test wants, by name. option is the fat pot's state: "cooked" (the default), "burnt" or "raw".
local GIVES = {
    head = function(count) give(F.FISH_HEAD, count) end,
    stock = function(count) give("TraditionalPreservationFishMeat.PotOfFishHeadStock", count) end,
    boneBroth = function(count) give("TraditionalPreservationFishMeat.PotOfBoneBroth", count) end,
    bonesPot = function(count)
        for _ = 1, count do
            local pot = instanceItem("TraditionalPreservationFishMeat.PotOfBones")
            pot:getModData()[F.BONES_KEY] = { { fullType = "Base.AnimalBone" }, { fullType = "Base.AnimalBone" } }
            pot:setCooked(true)
            getPlayer():getInventory():AddItem(pot)
        end
    end,
    chickenStock = function(count) give("TraditionalPreservationFishMeat.PotOfChickenStock", count) end,
    soups = function(count)
        for _, stock in ipairs({ "FishHead", "BoneBroth", "Chicken" }) do
            for _, dish in ipairs({ "Soup", "Stew" }) do give("TraditionalPreservationFishMeat.PotOf" .. stock .. dish, count) end
        end
    end,
    salt = function(count) give("Base.Salt", count) end,
    fat = function(count) for _, item in ipairs(F.fatItems()) do give(item, count) end end,
    fatPot = function(count, option)
        for _, pot in ipairs(give("TraditionalPreservationFishMeat.PotOfPorkFat", count)) do
            if option == "burnt" then pot:setBurnt(true) elseif option ~= "raw" then pot:setCooked(true) end
        end
    end,
    crock = function(count)
        local batch = F.newPottedBatch()
        for _ = 1, F.POTTED_MAX do F.addPottedCut(batch, instanceItem("Base.Steak")) end
        batch = F.sealPotted(batch, nil)
        for _, crock in ipairs(give(F.CROCK, count)) do F.fillCrock(crock, batch, "Base.ClayJarGlazed") end
    end,
    -- A Potted Meat portion as Scoop Out a Portion gives it (500 kcal), for adding to a stew or a stir fry.
    pottedPortion = function(count) give(F.POTTED_SCOOP, count) end,
}
GIVES.blood = function(count, option)
    local treatmentsOf = { cured = { "Cured" } }
    local now = getGameTime():getWorldAgeHours()
    for _, bucket in ipairs(give("Base.Bucket", count)) do
        bucket:getFluidContainer():addFluid(FluidType.AnimalBlood, 4)
        FluidAgeing.look(bucket, now)
        for _, treatment in ipairs(treatmentsOf[option] or {}) do FluidAgeing.treat(bucket, now, treatment) end
        local fluidAge = bucket:getModData()[FluidAgeing.KEY]
        if option == "spoiled" and fluidAge then
            fluidAge.age = F.BLOOD_SPOIL_HOURS
            FluidAgeing.apply(bucket:getFluidContainer(), fluidAge, F.BLOOD_FLUID_KIND)
        end
    end
end
GIVES.casings = function(count) give(F.CASING_ITEM, count) end
GIVES.saltedCasings = function(count) give("TraditionalPreservationFishMeat.SaltedCasings", count) end
GIVES.blackPudding = function(count) give("TraditionalPreservationFishMeat.BlackPudding", count) end
-- Boiled links, cooked as the pot gives them (the Smokehouse takes only cooked ones); "stale" a day short of a week.
GIVES.bloodSausage = function(count, option)
    for _, item in ipairs(give(F.BLOOD_SAUSAGE, count)) do
        item:setCooked(true)
        if option == "stale" then item:setAge(item:getOffAge() - 0.1) end
    end
end
GIVES.smokedBloodSausage = function(count)
    for _, item in ipairs(give(F.SMOKED_BLOOD_SAUSAGE, count)) do item:setCooked(true) end
end
-- Raw links (the Smokehouse takes only raw ones); "seasoned" with garlic, pepper and oregano (as TP Core's Season
-- menu puts them in, nothing taken), "stale" a tenth of a day from going off.
local function seasoned()
    return { bonus = 3 * F.SEASONING_UNHAPPY, boredom = 3 * F.SEASONING_BOREDOM, spices = { "Base.Garlic", "Base.Pepper", "Base.Oregano" } }
end
GIVES.freshSausage = function(count, option)
    for _, item in ipairs(give(F.FRESH_SAUSAGE, count)) do
        if option == "seasoned" then Season.carryOver(item, seasoned()) end
        if option == "stale" then item:setAge(item:getOffAge() - 0.1) end
    end
end
GIVES.smokedSausage = function(count, option)
    for _, item in ipairs(give(F.SMOKED_SAUSAGE, count)) do
        item:setCooked(true)
        if option == "seasoned" then Season.carryOver(item, seasoned()) end
    end
end
local GIVE_NAMES = "head, stock, boneBroth, bonesPot (a cooked Pot of Bones, 2 Animal Bones in it), chickenStock, soups (one of each stock's soup and stew), salt, fat (one of each raw fat), fatPot (option \"burnt\" or \"raw\"), crock, blood (a Bucket of 4 L; option \"cured\" or \"spoiled\"), casings, saltedCasings, blackPudding, bloodSausage (boiled; option \"stale\": 0.1 days from stale), smokedBloodSausage, freshSausage (raw; option \"seasoned\" or \"stale\"), smokedSausage (option \"seasoned\")"

function TPFM.give(name, count, option)
    if not GIVES[name] then return say("Things: " .. GIVE_NAMES) end
    GIVES[name](count or 1, option)
    say(string.format("Gave %d %s%s. Spawned food has the item's default values.", count or 1, name, option and (" (" .. option .. ")") or ""))
end

-- What a test of kind needs.
-- The racks' kit: salt fish at each rung's size (3 small, 2 at 2 kg for a frame, 3 kg for a Beam, 6 kg for a Gantry,
-- 13 kg for none), a gutted fish for the cold, and meat: 2 Corned Steaks, a Country Cured Beef (no open frame) and a
-- Corned Pork Chop (the Smokehouse's only).
local function giveRackKit()
    local inventory = getPlayer():getInventory()
    for _, weight in ipairs({ 0.5, 0.5, 0.5, 2, 2, 3, 6, 13 }) do
        local fish = curedFish("Base.Walleye", weight)
        setWeight(fish, weight)
        inventory:AddItem(fish)
    end
    local gutted = instanceItem(F.GUTTED_FISH)
    F.carry(instanceItem("Base.Walleye"), gutted)
    setWeight(gutted, 1.5)
    inventory:AddItem(gutted)
    inventory:AddItem(curedCut("Base.Steak"))
    inventory:AddItem(curedCut("Base.Steak"))
    inventory:AddItem(curedCut("Base.Beef", true))
    inventory:AddItem(curedCut("Base.PorkChop"))
    say("Gave the racks' kit: 8 salt Walleye (0.5 x3, 2 x2, 3, 6, 13 kg), a gutted Walleye (1.5 kg), 2 Corned Steaks, a Country Cured Beef, a Corned Pork Chop.")
end

-- The foods kept by place (...Keeping.lua): one of each whole piece and slice, spawned plain at age 0.
local function giveKeptKit()
    local types = {}
    for fullType in pairs(F.KEPT_TYPES) do table.insert(types, fullType) end
    table.sort(types)
    for _, fullType in ipairs(types) do
        local item = give(fullType)[1]
        -- Smoked links are cooked, as GIVES gives them.
        if item and fullType:find("Sausage") then item:setCooked(true) end
    end
    say("Gave one of each food kept by place (" .. #types .. "): put them in a fridge, a basement and a room, then TPFM.kept() by each.")
end

local KITS = {
    kept = { about = "one of each dried, smoked and cured food kept by place, whole pieces and slices, for the keeping by place", give = giveKeptKit },
    rack = { about = "salt Walleye at every rack's size (0.5 x3, 2 x2, 3, 6, 13 kg), a gutted Walleye, 2 Corned Steaks, a Country Cured Beef and a Corned Pork Chop, for the racks' menu and refusals", give = giveRackKit },
    potted = { about = "2 Pots, 2 Lard, Salt, a Steak, Beef, Pork Chop and Pork, a Chicken leg, Turkey Legs, Turkey Wings and Rabbit Meat, and a Ceramic Jar, Glazed Ceramic Jar and Ceramic Pot, for Potted Meat",
        "Base.Pot", "Base.Pot", "Base.Lard", "Base.Lard", "Base.Salt", "Base.Steak", "Base.Beef", "Base.PorkChop",
        "Base.Pork", "Base.Chicken", "Base.TurkeyLegs", "Base.TurkeyWings", "Base.Rabbitmeat", "Base.ClayJar",
        "Base.ClayJarGlazed", "Base.ClayPot" },
    stock = { about = "what every stock takes: a Fish Head, 2 Animal Bones, a Large Animal Bone, 6 Small Animal Bones, 2 Chicken Feet, a hen's and a turkey's head, 5 Pots (fill them with 1.5 L of water) and 4 Bowls",
        F.FISH_HEAD,
        "Base.AnimalBone", "Base.AnimalBone", "Base.LargeAnimalBone", "Base.SmallAnimalBone", "Base.SmallAnimalBone",
        "Base.SmallAnimalBone", "Base.SmallAnimalBone", "Base.SmallAnimalBone", "Base.SmallAnimalBone", "Base.ChickenFoot",
        "Base.ChickenFoot", "Base.Chicken_Hen_Brown_Head", "Base.Turkey_Hen_Head", "Base.Pot", "Base.Pot", "Base.Pot", "Base.Pot", "Base.Pot", "Base.Bowl", "Base.Bowl", "Base.Bowl", "Base.Bowl" },
    glue = { about = "6 Fish Heads and an empty Crafted Bottle for fish glue, 2 Animal Bones (Boil Bones, cook, Take Out the Bones, then smash them) for bone glue, a Glue Jelly and a Glue Cake, and 2 Pots",
        F.FISH_HEAD, F.FISH_HEAD, F.FISH_HEAD, F.FISH_HEAD, F.FISH_HEAD, F.FISH_HEAD, "Base.BottleCrafted",
        "Base.AnimalBone", "Base.AnimalBone", F.GLUE_JELLY, F.GLUE_CAKE, "Base.Pot", "Base.Pot" },
    poultry = { about = "a whole Chicken and Turkey, a Chicken leg, Wing and Fillet, Turkey Legs, Wings and Fillet, Rabbit Meat, a Steak, 2 Salt and a Kitchen Knife, for hot smoked poultry (TPFM.meat(\"ChickenWhole\", 1, \"hotSmoked\") to carve at once)",
        "Base.ChickenWhole", "Base.TurkeyWhole", "Base.Chicken", "Base.ChickenWings", "Base.ChickenFillet", "Base.TurkeyLegs",
        "Base.TurkeyWings", "Base.TurkeyFillet", "Base.Rabbitmeat", "Base.Steak", "Base.Salt", "Base.Salt",
        "Base.KitchenKnife" },
    blood = { about = "a Bucket of 4 L of fresh blood, an Empty Jar, a Baking Pan, a Pot, every filler (Oats, Rice, 12 grains each of Barley, Rye and Wheat), Lard, Pork Fat, 4 Salt, Vinegar, Raw Casings, Salted Casings and a Kitchen Knife, for black pudding and blood sausage (fill the Pot with 1.5 L of water); 6 boiled Blood Sausages for the Smokehouse and a Smoked Blood Sausage",
        counts = { ["Base.BarleySeed"] = 12, ["Base.RyeSeed"] = 12, ["Base.WheatSeed"] = 12 },
        "Base.EmptyJar", "Base.BakingPan", "Base.Pot", "Base.OatsRaw", "Base.Rice", "Base.Lard",
        "TraditionalPreservationFishMeat.PorkFat", "Base.Salt", "Base.Salt", "Base.Salt", "Base.Salt", "Base.Vinegar2",
        F.CASING_ITEM, "TraditionalPreservationFishMeat.SaltedCasings", "Base.KitchenKnife",
        give = { blood = 1, bloodSausage = 6, smokedBloodSausage = 1 } },
    tub = { about = "a Plank, a Flat Stone, 5 Salt and a Kitchen Knife for the Salting Tub, with 2 Steaks, Beef, Pork, a Leg of Pork and a whole Chicken; for fish, TPFM.fish(\"Bluegill\", 4, 0.5) goes in whole and TPFM.fish(\"Walleye\", 2, 3) is gutted first",
        "Base.Plank", "Base.FlatStone", "Base.Salt", "Base.Salt", "Base.Salt", "Base.Salt", "Base.Salt", "Base.KitchenKnife",
        "Base.Steak", "Base.Steak", "Base.Beef", "Base.Pork", F.LEG_OF_PORK, "Base.ChickenWhole" },
    sausage = { about = "2 Pork, a Pork Chop, Beef, Venison, Pork Fat, Lard, 2 Salt, Garlic, Onion, Pepper, Oregano, Thyme, Sage (to season links), 2 Salted Casings, a Pot and a Kitchen Knife, for Smoked Sausage (fill the Pot with 1.5 L of water); 6 raw Fresh Sausages for the Smokehouse and a seasoned Smoked Sausage",
        "Base.Pork", "Base.Pork", "Base.PorkChop", "Base.Beef", "Base.Venison", "TraditionalPreservationFishMeat.PorkFat",
        "Base.Lard", "Base.Salt", "Base.Salt", "Base.Garlic", "Base.Onion", "Base.Pepper", "Base.Oregano", "Base.Thyme", "Base.Sage",
        "TraditionalPreservationFishMeat.SaltedCasings", "TraditionalPreservationFishMeat.SaltedCasings", "Base.Pot",
        "Base.KitchenKnife",
        give = { freshSausage = 6 }, giveOptions = { smokedSausage = "seasoned" } },
}

function TPFM.kit(kind)
    local kit = KITS[kind]
    if not kit then
        -- In name order, the same every time (rule 9).
        local names = {}
        for name in pairs(KITS) do table.insert(names, name) end
        table.sort(names)
        for _, name in ipairs(names) do say("TPFM.kit(\"" .. name .. "\"): " .. KITS[name].about) end
        return
    end
    -- A kit's own give function does it all; a give table (below) adds GIVES to the list.
    if type(kit.give) == "function" then return kit.give() end
    for _, fullType in ipairs(kit) do give(fullType) end
    for fullType, count in pairs(kit.counts or {}) do give(fullType, count) end
    for name, count in pairs(kit.give or {}) do GIVES[name](count) end
    for name, option in pairs(kit.giveOptions or {}) do GIVES[name](1, option) end
    say("Gave " .. kit.about .. ".")
end

-- Animals within ANIMAL_REACH tiles: a live one's weight and the blood it would give (the game's own sum), and a
-- carcass's blood left. The game's Animal Info window shows no weight.
local ANIMAL_REACH = 6
function TPFM.animals()
    local square, cell, found = getPlayer():getSquare(), getCell(), 0
    for dx = -ANIMAL_REACH, ANIMAL_REACH do
        for dy = -ANIMAL_REACH, ANIMAL_REACH do
            local there = cell:getGridSquare(square:getX() + dx, square:getY() + dy, square:getZ())
            local animals = there and there:getAnimals()
            for i = 0, animals and animals:size() - 1 or -1 do
                local animal = animals:get(i)
                local weight = animal:getData():getWeight()
                say(string.format("%s (%s): %.0f kg, blood %.2f L (%.1f cl a kg)", animal:getFullName(), animal:getAnimalType(),
                    weight, animal:getBloodQuantity(), weight > 0 and animal:getBloodQuantity() * 100 / weight or 0))
                found = found + 1
            end
            local bodies = there and there:getDeadBodys()
            for i = 0, bodies and bodies:size() - 1 or -1 do
                local bodyModData = bodies:get(i):getModData()
                if bodyModData.AnimalType then
                    say(string.format("Carcass of a %s: %.2f L of blood left", tostring(bodyModData.AnimalType), tonumber(bodyModData.BloodQty) or 0))
                    found = found + 1
                end
            end
        end
    end
    if found == 0 then say("No animal or carcass within " .. ANIMAL_REACH .. " tiles.") end
end

-- The blood the player carries (bags included): its fluid, treatments, age against its spoiling, and place. With
-- hours, each fluidAge is first aged that many hours at the reference (20 C).
function TPFM.blood(hours)
    local now = getGameTime():getWorldAgeHours()
    local items = getPlayer():getInventory():getAllEvalRecurse(function(item)
        local usable, spoiled = F.bloodIn(item)
        return usable + spoiled > 0
    end)
    if items:size() == 0 then return say("You carry no blood.") end
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local fluidAge, fluidKind = FluidAgeing.look(item, now)
        if fluidAge and hours then
            fluidAge.age = fluidAge.age + hours
            FluidAgeing.apply(item:getFluidContainer(), fluidAge, fluidKind)
        end
        if not fluidAge then
            say(item:getDisplayName() .. ": no fluidAge (blood ageing off?)")
        else
            local state = FluidAgeing.state(fluidAge, fluidKind)
            local left = FluidAgeing.hoursLeft(fluidAge, fluidKind)
            say(string.format("%s: %.2f L, %s, %s, age %.1f h, %s, in %s", item:getDisplayName(),
                item:getFluidContainer():getAmount(), item:getFluidContainer():getUiName(), state and state.name or "untreated",
                fluidAge.age, left and string.format("spoils in %.1f h at 20 C", left) or "spoiled", tostring(fluidAge.place)))
        end
    end
end

-- Crocks carried, and in containers within TP Core's PlaceKeepingUI.REACH tiles on the player's floor.
local function nearbyCrocks()
    return PlaceKeepingUI.near({ [F.CROCK] = true })
end

function TPFM.crocks()
    if not F.pottedByPlace() then say("Potted Meat keeping by place is off in the sandbox.") end
    local crocks = nearbyCrocks()
    if #crocks == 0 then return say("No Crock of Potted Meat on you or within " .. PlaceKeepingUI.REACH .. " tiles.") end
    for _, crock in ipairs(crocks) do
        say(F.POTTED.describe(crock) .. (crock:getModData().tpfmOpened and ", opened" or ""))
    end
end

function TPFM.keep(days)
    days = days or 10
    local crocks = nearbyCrocks()
    for _, crock in ipairs(crocks) do F.POTTED.age(crock, days) end
    say(string.format("Kept %d crock(s) for %d days at their places. TPFM.crocks() to see them.", #crocks, days))
end

-- The foods kept by place (...Keeping.lua) carried, and in containers within reach.
local function nearbyKept()
    return PlaceKeepingUI.near(F.KEPT_TYPES)
end

function TPFM.kept()
    if not F.keptByPlace() then say("Dried, smoked and cured foods keeping by place is off in the sandbox.") end
    local foods = nearbyKept()
    if #foods == 0 then return say("No dried, smoked or cured food kept by place on you or within " .. PlaceKeepingUI.REACH .. " tiles.") end
    for _, item in ipairs(foods) do
        local keeper = F.keptKeeper(item)
        say(keeper and keeper.describe(item) or (item:getDisplayName() .. ": burnt, vanilla's clock"))
    end
end

function TPFM.keepKept(days)
    days = days or 10
    local foods, kept = nearbyKept(), 0
    for _, item in ipairs(foods) do
        if F.ageFood(item, days) then
            F.rename(item)
            kept = kept + 1
        end
    end
    say(string.format("Kept %d food(s) for %d days at their places. TPFM.kept() to see them.", kept, days))
end

function TPFM.fatRows()
    say("Butchering fat is " .. (F.fatEnabled() and "on" or "off") .. " in the sandbox.")
    for _, row in ipairs(F.FAT_ROWS) do
        for _, name in ipairs(row.animals) do
            local found = "no row"
            local animal = AnimalPartsDefinitions.animals[name]
            for _, part in ipairs(animal and animal.parts or {}) do
                if part.item == row.item then found = string.format("%s %g-%g", row.item, part.minNb, part.maxNb) end
            end
            say(name .. ": " .. (animal and found or "not in vanilla's table"))
        end
    end
end

function TPFM.pallet()
    local Tiles = require "TraditionalPreservationFishMeat/Tiles"
    local player = getPlayer()
    local px, py, z = math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ())
    for x = px - 3, px + 3 do
        for y = py - 3, py + 3 do
            local square = getCell():getGridSquare(x, y, z)
            local objects = square and square:getObjects()
            for i = 0, objects and objects:size() - 1 or -1 do
                local isoObject = objects:get(i)
                if isoObject:getSprite() and isoObject:getSprite():getName() == Tiles.PALLET and isoObject:getContainer() then
                    local place = Weather.placeOf(isoObject)
                    local count, ripest = 0, 0
                    F.eachStockfish(isoObject:getContainer(), function(fish)
                        count = count + 1
                        ripest = math.max(ripest, F.ripeness(fish))
                    end)
                    say(string.format("Pallet at %d,%d floor %d: %s, ripens x%.1f (%d days to ripe). Stack: %s. %d stockfish, ripest %.0f%%.",
                        x, y, z, place, F.palletSpeed(place), F.MATURE_DAYS / F.palletSpeed(place),
                        tostring(F.palletLevel(isoObject:getContainer()) or "none"), count, ripest * 100))
                    return
                end
            end
        end
    end
    say("No Stockfish Pallet within 3 tiles on this floor.")
end

-- The Smokehouses within 3 tiles, once each by the tile that keeps the record (Smokehouse.recordTile), each with
-- its joined Stone Hearth (or nil).
local function smokehouses()
    local player, found, seen = getPlayer(), {}, {}
    local cell, x, y, z = getCell(), math.floor(player:getX()), math.floor(player:getY()), player:getZ()
    for dx = -3, 3 do
        for dy = -3, 3 do
            local tile = Smokehouse.chamberOn(cell:getGridSquare(x + dx, y + dy, z))
            local record = tile and Smokehouse.recordTile(tile)
            if record and not seen[record] then
                seen[record] = true
                table.insert(found, { tile = record, stoneHearth = Smokehouse.joinedStoneHearth(tile) })
            end
        end
    end
    return found
end

function TPFM.smoke()
    local Fire = require "TraditionalPreservationCore/Fire"
    local found = smokehouses()
    for _, shed in ipairs(found) do
        local fire = shed.stoneHearth and Fire.fireModData(shed.stoneHearth:getModData())
        say(string.format("Smokehouse at %d,%d: %s", shed.tile:getX(), shed.tile:getY(), fire and string.format(
            "fire %s, stoked %.1f h, banked %.1f h, session %s (%.1f h)", tostring(fire.fireMode), fire.stokedHours or 0,
            fire.bankedHours or 0, fire.session and string.format("%.2f", fire.session) or "none", Fire.sessionHours(fire))
            or "no Stone Hearth joined"))
        local rack = F.rackNow(shed.tile)
        local now = getGameTime():getWorldAgeHours()
        for _, piece in ipairs(rack.pieces or {}) do
            local state = piece.state
            say(string.format("  piece %s %s (%.2f kg): hot %.1f of %s h, smoke %.1f of %.1f h%s, dried %.0f h%s", tostring(piece.id), piece.name or piece.fullType,
                piece.weight or 0, state.hotSmokeHours or 0,
                state.hotSmokeHoursNeeded and string.format("%.0f", state.hotSmokeHoursNeeded) or "-", state.coldSmokeHours or 0, F.coldNeed(state) or 0,
                F.coldDone(state) and " (Cold Smoked)" or "", state.dried or 0,
                state.cooked and ", cook done" or F.pieceDone(piece) and ", done" or ""))
            if state.sausage then
                say(string.format("    %s: %s, stale in %.1f h",
                    state.sausage == "pork" and "fresh sausage (hot run)" or "blood sausage", state.smokedAt
                    and string.format("smoked %.1f h ago", now - state.smokedAt) or "not smoked yet",
                    (state.staleAt or now) - now))
            end
            if state.cureNeed then
                say(string.format("    meat: dry curing needs %.0f h%s%s", state.cureNeed, state.noHotSmoke and ", a leg: no hot cook" or "",
                    state.underCured and string.format(", under-salted, %.0f%% spoiled", (state.underSpoiled or 0) * 100) or ""))
            end
        end
        if #(rack.pieces or {}) == 0 then say("  nothing hanging") end
    end
    if #found == 0 then say("No Smokehouse within 3 tiles on this floor.") end
end

function TPFM.stoke(hours)
    local Fire = require "TraditionalPreservationCore/Fire"
    for _, shed in ipairs(smokehouses()) do
        local fire = shed.stoneHearth and Fire.fireModData(shed.stoneHearth:getModData())
        if fire and fire.session then
            fire.stokedHours = (fire.stokedHours or 0) + (hours or 1)
            say(string.format("Session now %.1f h", Fire.sessionHours(fire)))
        else
            say("No stoked session running: join a Stone Hearth and stoke it first.")
        end
    end
end

-- Adds banked hours (default 6) to the joined Stone Hearths' record, as if they had smouldered that long.
function TPFM.bank(hours)
    local Fire = require "TraditionalPreservationCore/Fire"
    for _, shed in ipairs(smokehouses()) do
        local fire = shed.stoneHearth and Fire.fireModData(shed.stoneHearth:getModData())
        if fire then
            fire.bankedHours = (fire.bankedHours or 0) + (hours or 6)
            say(string.format("Added %.0f banked hours (the fire's record is now %.1f h in all).", hours or 6, fire.bankedHours))
            local outdoors = F.getLedger().temperature or 0
            if outdoors > F.COLD_SMOKE_MAX then
                say(string.format("It is %.0f C outdoors: over %d C banked hours don't count as smoke. TPFM.addSmoke(hours) gives the pieces smoke whatever the weather.",
                    outdoors, F.COLD_SMOKE_MAX))
            end
        else
            say("No Stone Hearth joined to this Smokehouse.")
        end
    end
end

-- Adds hours of smoke (default 60) straight to every piece still hanging in those Smokehouses, whatever the weather
-- or the fire. The next look (the World's, or Smokehouse Info) finishes the ones that had their smoke.
function TPFM.addSmoke(hours)
    hours = hours or 60
    local pieces = 0
    for _, shed in ipairs(smokehouses()) do
        for _, piece in ipairs(F.rackNow(shed.tile).pieces or {}) do
            if not F.pieceDone(piece) then
                local state = piece.state
                state.coldSmokeHours = (state.coldSmokeHours or 0) + hours
                pieces = pieces + 1
                say(string.format("Piece %s %s: %.0f of %.0f h of smoke.", tostring(piece.id), piece.name or piece.fullType,
                    state.coldSmokeHours, F.coldNeed(state) or 0))
            end
        end
    end
    if pieces == 0 then say("No piece hanging in a Smokehouse within 3 tiles.") end
end

-- The racks' piece records: hang what you carry at once, and open Rack Info, for quick checks.
local RACK_RADIUS = 3

local function nearestRack()
    local player = getPlayer()
    local cell, x, y, z = getCell(), math.floor(player:getX()), math.floor(player:getY()), player:getZ()
    local best, bestDistance
    for dx = -RACK_RADIUS, RACK_RADIUS do
        for dy = -RACK_RADIUS, RACK_RADIUS do
            local square = cell:getGridSquare(x + dx, y + dy, z)
            local objects = square and square:getObjects()
            for i = 0, objects and objects:size() - 1 or -1 do
                local object = objects:get(i)
                local distance = dx * dx + dy * dy
                if TraditionalPreservationFishMeatRackUI.isRack(object) and (not bestDistance or distance < bestDistance) then
                    best, bestDistance = object, distance
                end
            end
        end
    end
    return best
end

function TPFM.rackHang()
    local station = nearestRack()
    if not station then return say(string.format("No Drying Frame, Hanging Beam or Gantry within %d tiles on this floor.", RACK_RADIUS)) end
    local rack, hanger, place = F.rackOf(station), F.hangerOf(station), Weather.placeOf(station)
    local ledger, now = F.getLedger(), getGameTime():getWorldAgeHours()
    local inventory = getPlayer():getInventory()
    local items, hung = inventory:getItems(), 0
    local carried = {}
    for i = 0, items:size() - 1 do table.insert(carried, items:get(i)) end
    for _, item in ipairs(carried) do
        if instanceof(item, "Food") then
            local refusal = F.rackRefusal(rack, hanger, place, item)
            if refusal then
                if F.fishRefusal(item:getFullType()) == nil then say(item:getDisplayName() .. ": " .. getText(refusal)) end
            else
                F.hangPiece(rack, item, place, ledger, now)
                inventory:Remove(item)
                hung = hung + 1
            end
        end
    end
    say(string.format("Hung %d piece(s) on the %s at %d,%d (%s). It holds %d piece(s), %.1f kg. TPFM.rackInfo() to see them.",
        hung, hanger.name, station:getX(), station:getY(), tostring(place), F.rackCount(rack), F.rackWeight(rack)))
end

function TPFM.rackInfo()
    local station = nearestRack()
    if not station then return say(string.format("No Drying Frame, Hanging Beam or Gantry within %d tiles on this floor.", RACK_RADIUS)) end
    TraditionalPreservationFishMeatRackUI.open(getPlayer(), station)
end

say("Debug commands loaded. Type TPFM.help() in the Lua console.")
