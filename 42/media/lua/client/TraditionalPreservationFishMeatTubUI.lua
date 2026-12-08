-- Traditional Preservation (Fish & Meat): this mod's words on TP Core's Salting Tub (its menu and window are Core's
-- SaltingTubUI since Core 0.1.82; they were this file's). The tub's texts stay this mod's own: fish and meat, the three
-- cures and every refusal, as they always read.
local SaltingTubUI = require "TraditionalPreservationCore/SaltingTubUI"
local UI = require "TraditionalPreservationCore/UI"
local F = TraditionalPreservationFishMeat

local say = UI.say
local KEY = "IGUI_TraditionalPreservationFishMeat_"
local MENU = "ContextMenu_TraditionalPreservationFishMeat_"
-- Refusals with a key of their own elsewhere in the mod; the rest are Tub<refusal>.
local REFUSAL_KEYS = { CharqueOff = KEY .. "CharqueOff", Mixed = KEY .. "MixedTub", Full = KEY .. "Full",
    LegNeedsLongCure = KEY .. "LegNeedsLongCure", HotOnlyShortCure = KEY .. "HotOnlyShortCure" }

SaltingTubUI.words({
    info = MENU .. "TubInfo", put = MENU .. "TubPut", putNothing = MENU .. "TubPutNothing", all = MENU .. "TubAll",
    one = MENU .. "TubOne", unpack = MENU .. "TubUnpack", take = MENU .. "TubTake", unseal = MENU .. "TubUnseal",
    noneCarried = KEY .. "TubNoneCarried", unpackHelp = KEY .. "TubUnpackHelp", unsealHelp = KEY .. "TubUnsealHelp",
    stage = KEY .. "TubStage", help = KEY .. "TubHelp", readyIn = KEY .. "TubReadyIn", paused = KEY .. "Paused",
    infoEmpty = KEY .. "InfoEmpty", bandEmptyText = KEY .. "TubBandEmptyText", bandPackingText = KEY .. "TubBandPackingText",
    bandDoneText = KEY .. "TubBandDoneText", bandSpoiling = KEY .. "TubBandSpoiling", bandSpoilingText = KEY .. "TubBandSpoilingText",
    bandPausedText = KEY .. "TubBandPausedText", bandCuringText = KEY .. "TubBandCuringText", barText = KEY .. "TubBarText",
    holdsNone = KEY .. "TubHoldsNone", holdsWeight = KEY .. "TubHoldsWeight", dropPut = KEY .. "TubDropPut",
    noteDrag = KEY .. "TubNoteDrag", note = KEY .. "TubNote", buttonOne = KEY .. "TubButtonOne",
    buttonAll = KEY .. "TubButtonAll", buttonUnpack = KEY .. "TubButtonUnpack", spoilingWarmCure = KEY .. "SpoilingWarmCure",
    spoilingLongCure = KEY .. "SpoilingLongCure",
    spoiled = KEY .. "Spoiled",
    holdsName = KEY .. "TubHoldsName", holdsCount = KEY .. "TubHoldsCount", contents = KEY .. "TubContents",
    lore = KEY .. "TubLore",
    start = MENU .. "TubStart", button = KEY .. "TubButtonStart", startHelp = KEY .. "TubStartHelp",
    bar = { fish = KEY .. "InfoCure", corn = KEY .. "InfoCorn", long = KEY .. "InfoLongCure" },
    refusal = function(refusal, tub)
        return say(REFUSAL_KEYS[refusal] or KEY .. "Tub" .. refusal, F.tubSalt(tub), F.MIN_SLICE_WEIGHT, F.SALT_WHOLE_MAX)
    end,
})
