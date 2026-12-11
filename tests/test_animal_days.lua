-- Checks AnimalDays outside the game: an animal coming and going in part-days keeps ageing and its pregnancy moves on
-- by the calendar, one vanilla ran ahead is set back, a whole-day catch-up of vanilla's isn't counted twice, a new pregnancy starts its own count, wild
-- animals and the sandbox off are left alone, old records are dropped, and the animal report's line. Run from the mod folder:
-- luajit tests/test_animal_days.lua
local H = dofile((os.getenv("TPCORE") or "../TraditionalPreservationCore") .. "/tests/harness.lua")
local check = H.check
H.useModPaths()
H.installModData()
H.installEvents()

local AnimalDays = require "TraditionalPreservationFishMeat/AnimalDays"

-- An animal as the engine has it: vanilla's own day rule is not run here, only what AnimalDays calls.
local nextId = 0
local function animal(o)
    nextId = nextId + 1
    local id = nextId
    local data = { age = o.age or 500, pregnant = o.pregnancy ~= nil, pregnancy = o.pregnancy or 0, grown = 0 }
    function data:getAge() return self.age end
    function data:setAge(age) self.age = age end
    function data:growUp()
        self.grown = self.grown + 1
        if self.pregnant then self.pregnancy = self.pregnancy + 1 end
    end
    function data:isPregnant() return self.pregnant end
    function data:getPregnancyTime() return self.pregnancy end
    function data:setPregnancyTime(days) self.pregnancy = days end
    local self = { data = data, hours = o.hours or data.age * 24, wild = o.wild or false }
    function self:getHutch() return o.hutch end
    function self:needHutch() return o.needHutch == true end
    function self:getAnimalID() return id end
    function self:getData() return data end
    function self:isWild() return self.wild end
    function self:getHoursSurvived() return self.hours end
    function self:setHoursSurvived(hours) self.hours = hours end
    return self
end

local function jlist(items)
    return { size = function() return #items end, get = function(_, i) return items[i + 1] end }
end

-- Vanilla's catch-up on coming back: the time away in whole days only, the hour count back to whole days.
local function vanillaCatchUp(a, hoursAway)
    local days = math.floor(hoursAway / 24)
    a.data.age = a.data.age + days
    a.hours = a.data.age * 24
end

local bull = animal({ age = 502 })
AnimalDays.keep(bull, 1000)
-- Four days of coming and going: 20 hours away, back, 4 hours loaded (vanilla's live count gets no day), each day.
local now = 1000
for _ = 1, 4 do
    now = now + 20
    vanillaCatchUp(bull, 20)
    AnimalDays.keep(bull, now)
    now = now + 4
    bull.hours = bull.hours + 4
    AnimalDays.keep(bull, now)
end
check("four days of part-day trips: four days older, grown four times", bull.data.age == 506 and bull.data.grown == 4)
check("the hour count follows (vanilla's day rule sees nothing to add)", bull.hours == 506 * 24)
check("the record says how many days it kept", AnimalDays.recordOf(bull).kept == 4)

local cow = animal({ age = 640, pregnancy = 2 })
AnimalDays.keep(cow, 2000)
local t = 2000
for _ = 1, 3 do
    t = t + 20
    vanillaCatchUp(cow, 20)
    AnimalDays.keep(cow, t)
    t = t + 4
    cow.hours = cow.hours + 4
    AnimalDays.keep(cow, t)
end
check("the pregnancy moves on a day a day, not twice for the growUp", cow.data.pregnancy == 5 and cow.data.age == 643)
check("the record counts the pregnancy days it kept", AnimalDays.recordOf(cow).keptPregnancy == 3)

-- Vanilla's catch-up counting a midnight twice: the pregnancy is set back to its day from the conception.
local angus = animal({ age = 640, pregnancy = 2 })
AnimalDays.keep(angus, 7000)
angus.data.pregnancy = 5
local _, moved = AnimalDays.keep(angus, 7030)
check("a pregnancy vanilla ran ahead is set back to the calendar", angus.data.pregnancy == 3 and moved == -2)
check("the record counts the days taken back", AnimalDays.recordOf(angus).trimmedPregnancy == 2)
AnimalDays.keep(angus, 7030 + 24)
check("and it goes on from there a day a day", angus.data.pregnancy == 4)

-- A two-day trip: vanilla's catch-up counts the two whole days itself, and nothing is added twice.
local ewe = animal({ age = 458 })
AnimalDays.keep(ewe, 3000)
vanillaCatchUp(ewe, 48)
AnimalDays.keep(ewe, 3048)
check("a trip of whole days: vanilla's two days, none added", ewe.data.age == 460 and ewe.data.grown == 0)
vanillaCatchUp(ewe, 30)
AnimalDays.keep(ewe, 3078)
check("30 hours more: vanilla's one day, and the 6 hours over it kept for the next day",
    ewe.data.age == 461 and ewe.data.grown == 0 and AnimalDays.recordOf(ewe).hours == 461 * 24 + 6)

-- A birth and a new mating while away: the pregnancy count went down, so it counts from the new one.
local doe = animal({ age = 220, pregnancy = 40 })
AnimalDays.keep(doe, 4000)
doe.data.pregnancy = 1
AnimalDays.keep(doe, 4010)
check("a new pregnancy isn't pushed to the old one's day", doe.data.pregnancy == 1)
AnimalDays.keep(doe, 4010 + 48)
check("and counts on from its own conception", doe.data.pregnancy == 3)
doe.data.pregnant = false
AnimalDays.keep(doe, 4070)
check("no longer pregnant: the count is forgotten", AnimalDays.recordOf(doe).conceivedAt == nil)

local hare = animal({ age = 100, wild = true })
check("a wild animal is left alone", select(1, AnimalDays.keep(hare, 5000)) == 0 and AnimalDays.recordOf(hare) == nil)

local sheep = animal({ age = 300 })
SandboxVars = { TraditionalPreservationFishMeat = { AnimalsKeepTheirDays = false } }
AnimalDays.keepAll(jlist({ sheep }), 6000)
check("the sandbox off: nothing is kept", AnimalDays.recordOf(sheep) == nil)
SandboxVars = nil
AnimalDays.keepAll(jlist({ sheep }), 6000)
check("on: every animal in the list gets its record", AnimalDays.recordOf(sheep) ~= nil)
AnimalDays.keepAll(jlist({}), 6000 + AnimalDays.FORGET_HOURS + 1)
check("a record not seen for 60 days is dropped", AnimalDays.recordOf(sheep) == nil)

-- The animal report's line (TP Core's AnimalReport, Fish & Meat's line on it).
dofile("42/media/lua/client/TraditionalPreservationFishMeatAnimalReport.lua")
local reported = { getAnimalID = function() return 991 end }
check("no record: no line", AnimalDays.reportLine(reported) == nil)
AnimalDays.records()["991"] = { kept = 4, keptPregnancy = 0 }
check("an animal whose days TP kept says so", AnimalDays.reportLine(reported) == "days kept by TP: 4 of age, 0 of pregnancy")
AnimalDays.records()["991"] = { kept = 4, keptPregnancy = 1, trimmedPregnancy = 3 }
check("and the pregnancy days it took back", AnimalDays.reportLine(reported) == "days kept by TP: 4 of age, 1 of pregnancy (3 taken back)")
AnimalDays.records()["991"] = { kept = 4, keptPregnancy = 0, trimmedAge = 2 }
check("and the age it took back", AnimalDays.reportLine(reported) == "days kept by TP: 4 of age (2 taken back), 0 of pregnancy")
AnimalDays.records()["991"] = { kept = 0, keptPregnancy = 0 }
check("a record that kept nothing: no line", AnimalDays.reportLine(reported) == nil)
AnimalDays.records()["991"] = nil

-- The calendar decides: a pen's catch-up counted twice (vanilla's hours and age jumped ahead) is set back at the next
-- look, age and hours; real time away is ours already.
local rabbit = animal({ age = 340 })
AnimalDays.keep(rabbit, 5000)
rabbit.data.age, rabbit.hours = 342, 342 * 24 + 5   -- a reload counted the pen's last two days again
local added = AnimalDays.keep(rabbit, 5024)
check("a jump ahead of the calendar is set back: a day older in a day", added == 0 and rabbit.data.age == 341
    and rabbit.hours == 340 * 24 + 24 and AnimalDays.records()[tostring(rabbit:getAnimalID())].trimmedAge == 1)
local old = animal({ age = 100 })
AnimalDays.records()[tostring(old:getAnimalID())] = { hours = 90 * 24, at = 6000, kept = 0, keptPregnancy = 0 }
AnimalDays.keep(old, 6000)
check("a record from before never takes back the age the animal shows", old.data.age == 100
    and AnimalDays.records()[tostring(old:getAnimalID())].hours == 100 * 24)
local away = animal({ age = 200 })
AnimalDays.keep(away, 7000)
away.data.age, away.hours = 203, 203 * 24   -- vanilla's honest catch-up after three days away
AnimalDays.keep(away, 7000 + 3 * 24 + 5)
check("real time away is ours: three days away, three days older", away.data.age == 203)
local penned = animal({ age = 600 })
AnimalDays.keep(penned, 7000)
penned.data.age, penned.hours = 602, 602 * 24
AnimalDays.keep(penned, 7010)
check("a pen animal's two days in ten hours (a catch-up counted again) are set back", penned.data.age == 600
    and penned.hours == 600 * 24 + 10)

H.done()
