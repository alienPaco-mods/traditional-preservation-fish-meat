-- Traditional Preservation (Fish & Meat): what AnimalDays did for an animal, as a line of TP Core's animal report
-- (written on each save, for the long save's log).
local AnimalReport = require "TraditionalPreservationCore/AnimalReport"
local AnimalDays = require "TraditionalPreservationFishMeat/AnimalDays"

-- "days kept by TP: 4 of age, 1 of pregnancy (3 taken back)", or nil when it kept none.
function AnimalDays.reportLine(animal)
    local kept = AnimalDays.recordOf(animal)
    if not kept or ((kept.kept or 0) <= 0 and (kept.keptPregnancy or 0) <= 0 and (kept.trimmedPregnancy or 0) <= 0
        and (kept.trimmedAge or 0) <= 0) then
        return nil
    end
    return string.format("days kept by TP: %d of age", kept.kept or 0)
        .. ((kept.trimmedAge or 0) > 0 and string.format(" (%d taken back)", kept.trimmedAge) or "")
        .. string.format(", %d of pregnancy", kept.keptPregnancy or 0)
        .. ((kept.trimmedPregnancy or 0) > 0 and string.format(" (%d taken back)", kept.trimmedPregnancy) or "")
end

AnimalReport.addLine(AnimalDays.reportLine)
