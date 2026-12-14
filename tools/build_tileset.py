#!/usr/bin/env python3
"""Builds the Traditional Preservation (Fish & Meat) tileset (42/media/traditionalpreservationfishmeat.tiles and texturepacks/traditionalpreservationfishmeat.pack).

Tiles 2 and 3 are what shows in TP Core's Salting Tub packed with fish (the tub itself and its weighted overlay are
Core's since 0.1.82; 0, 1, 4 and 5 are left empty), and the overlays for meat, pork and a leg are at TUB_MEAT, after
everything else, so no tile number moves. The racks are TP Core's since 0.1.85 (its tools/rack_tiles.py paints them and
holds their geometry, imported here): tiles 6 and 7 (the Drying Frame) and 408 to 411 (the Hanging Beam and the Gantry)
are left empty. From tile 8 each rack's spots have their hanging tiles (SPOT_TILES a spot and face: four looks at
three stages and a rotten one a kind), made from vanilla's fish and meat icons, which TP Core's RackWorld layers on
top (this mod's kind's sprite). In every pair the even tile is face S and the odd one face E.

The racks' build icons are the racks with this mod's salt fish on them, so this builder writes them into TP Core's
textures (Item_DryingFrame.png, Item_DryingBeamMedium.png, Item_DryingBeamLarge.png).

It also writes the item icons and the fish model textures to 42/media/textures. The model textures are vanilla's
fish fillet recoloured and the Salt Cured (SaltPressedFish), Salt Dried and Cold Dried icons are vanilla's fish icons tinted, and the Half icons are those fish split open, so they read the game's files.

Usage: python3 tools/build_tileset.py [path/to/ProjectZomboid/projectzomboid]
Needs Pillow. Rerun after editing the colours or sizes below.
"""
import math
import os
import random
import re
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

CORE = Path(os.environ.get("TPCORE", Path(__file__).resolve().parents[2] / "TraditionalPreservationCore"))
sys.path.insert(0, str(CORE / "tools"))
import pzart  # noqa: E402
import cloth_art  # noqa: E402  TP Core's Drying Cloth: where its lots lie
import salting_tub_tiles as salting_tub  # noqa: E402  TP Core's: the tub and its bed of salt
from rack_tiles import (  # noqa: E402  TP Core's: the racks, their geometry and painters (Fish & Meat's until 0.1.85)
    FRAME_HALF_LENGTH, HOOK_SHIFT, LARGE_BEAM_Z, LARGE_FISH_SCALE, LARGE_HALF_LENGTH, LARGE_HOOK_SIZE, LARGE_HOOKS,
    LARGE_POST_RADIUS, MEDIUM_BEAM_Z, MEDIUM_FISH_SCALE, MEDIUM_HALF_LENGTH, MEDIUM_HOOK_SIZE, MEDIUM_HOOKS, POST_RADIUS,
    SLOTS, TWINE, TWINE_DROP, hook_tip, large_hooks, medium_hooks, paint_frame, paint_hook, paint_large_beam,
    paint_medium_beam, rail_point)
from pzart import FOOT, TILE_W, TILE_H, light_at, project, shrink, tint  # noqa: E402

GAME = Path.home() / ".local/share/Steam/steamapps/common/ProjectZomboid/projectzomboid"
NAME = "traditionalpreservationfishmeat"
# A tileset can't hold more than 512 tiles (pzart.MAX_SHEET_TILES), or the game drops the whole file and every
# station with it. Tiles are numbered straight through the sheets. The Lua reads these numbers from the generated Tiles.lua.
# Two sheets: the racks' hanging tiles (0.4.76, ROADMAP section 12 R5) fit where the stacks' were, so the third sheet
# (the stacks' rotten looks) is gone. Station tiles keep their numbers.
TILESETS = [NAME + "_01", NAME + "_02"]
COLUMNS = 8
SHEET_ROWS = [51, 61]
FIRST_SHEET_SIZE = COLUMNS * SHEET_ROWS[0]
SHEET_STARTS = [COLUMNS * sum(SHEET_ROWS[:n]) for n in range(len(SHEET_ROWS))]
NAME_TITLE = "TraditionalPreservationFishMeat"
PAGE_SIZE = 2048
SS = 4
# How much of the beam to keep from the top: enough for the fish, as the list draws icons small.
MOD_ICON_KEEP = 0.72
ICON_SIZE = 32

# The Salting Tub is TP Core's (0.1.82: its tub and weighted overlay are Core's tiles 16-19); tiles 0, 1, 4 and 5 that
# held them are left empty, so no tile number moves. What shows in a tub being packed with fish or meat stays here.
# The racks' tiles (TP Core's since 0.1.85), left empty here: the frame's 6 and 7, the beams' 408 to 411.
TUB_FILLED, FRAME = 2, 6
MEDIUM_BEAM, LARGE_BEAM = 408, 410
# What hangs on a rack, a spot at a time (0.4.76): SPOT_TILES tiles a spot and face, numbered as spot_index. The frame's
# from 8 (where its stack fish were), the Beam's from 412, the Gantry's after it; the rest of the old hanging numbers
# stay empty, so no station's tile moves.
FRAME_HANG, MEDIUM_HANG, LARGE_HANG = 8, 412, 532
FACES = ["S", "E"]
# The Stockfish Pallet (one face, like vanilla's crates) and its stack of stockfish at a third, two thirds and full.
PALLET, PALLET_STACK = 712, 713
# Tiles 856-869 held the Smokehouse chamber, its flue entries and the ham until it moved to TP Core (2026-11-13):
# left empty, so no later tile number moves.
# Bone glue on TP Core's Drying Cloth (0.4.148; mock WIP/TPCore/art/bone_glue_mock.png): a lot is a pot's two thin
# sheets at one of the cloth's five spots, wet (Glue Jelly), dry (Glue Cakes) or gone off; numbered as glue_index.
FIRST_GLUE = 880
GLUE_STATES = ["wet", "dry", "dead"]
GLUE_SHEETS = {
    "wet": dict(top=(236, 206, 132), side=(206, 170, 96), edge=(222, 190, 116), shine=(252, 238, 196)),
    "dry": dict(top=(176, 112, 40), side=(128, 74, 22), edge=(150, 92, 30), shine=(222, 160, 84)),
    "dead": dict(top=(132, 128, 96), side=(92, 90, 66), edge=(110, 106, 80), shine=(196, 200, 176)),
}
# The filled tub holding meat (step 82): one overlay per meat and face, as TUB_FILLED is for fish (tub_meat_index).
TUB_MEAT = 870
HAM_BONE = (232, 222, 196)  # a leg's bone end in the tub, as the Smokehouse's ham had it
TUB_MEATS = ["meat", "pork", "leg"]
# Raw cuts lying in the salt: the lean, its dark edge and the fat along one side.
BURIED_CUTS = {"meat": ((148, 50, 46), (98, 30, 32), (224, 206, 182)),
               "pork": ((208, 136, 130), (158, 92, 92), (236, 222, 202))}
BURIED_CUT_SPOTS = [(-11.0, -4.0, 21.0, 0.25), (11.0, -3.5, 19.0, 2.7), (0.0, 7.0, 23.0, -0.1)]  # x, y, length, angle
BURIED_LEG = (1.0, 1.0, 46.0, 0.12)  # one Leg of Pork fills the tub
BURIED_LEG_SKIN = (216, 176, 154)
BURIED_LEG_EDGE = (150, 104, 92)
JOIN = 0.02               # the back tile runs this far under the front one, so no seam shows
PALLET_LEVELS = [3, 6, 10]  # layers of fish
PALLET_SPRITE = "construction_01_5"  # vanilla's Empty Pallet, in Tiles2x.pack
PALLET_TOP_Z = 16  # its boards, in pixels above the floor
STACK_LAYER_Z = 5
STACK_HALF = 0.4  # how far the necks reach from the middle, in tiles
STACK_FISH_LENGTH = 0.44
STACK_ROW = [-0.3, -0.15, 0.0, 0.15, 0.3]  # where the fish of a row lie across it
STACK_FISH = ["Fish_Walleye", "Fish_Sauger", "Fish_PerchYellow"]
STACK_SHADE = 0.55  # the underside of each layer
STACK_BOTTOM_LIGHT = 0.8  # the lowest layer; the top one is 1

SQUASH = 0.5
IRON = (70, 71, 75)
IRON_LIT = (104, 105, 110)
SALT_GRAIN = (222, 218, 204, 255)
BURIED_FISH = (122, 130, 128)
BURIED_FISH_BACK = (78, 86, 88)
BURIED_FISH_SPOTS = [(-10.0, -4.0, 24.0, 0.3), (11.0, -3.0, 22.0, 2.8), (0.0, 7.0, 26.0, -0.12)]  # x, y, length, angle
SALT_WEATHER = 0.3
STICK_WEATHER = 0.32
FISH_WEATHER = 0.14

# A hanging fish fades from the first of these to the last as it dries, and salt blooms on it.
FISH_STAGES = 5
# Each look a hanging fish can have gets a full set of tiles: whole, then gutted and half for cold drying,
# then gutted and half for salt drying, named for the Lua's STYLE_ values.
STYLE_NAMES = ["SALT", "GUTTED", "HALF", "SALT_GUTTED", "SALT_HALF"]
FISH_STYLES = len(STYLE_NAMES)
GUTTED_STYLES, HALF_STYLES, COLD_STYLES = (1, 3), (2, 4), (1, 2)
FRESH_FISH = dict(colour=(226, 224, 212), strength=0.42, grains=5)
DONE_FISH = dict(colour=(120, 76, 40), strength=0.62, grains=3)
FRESH_COLD_FISH = dict(colour=(222, 200, 188), strength=0.2, grains=0)
DONE_COLD_FISH = dict(colour=(170, 164, 146), strength=0.65, grains=0)
# Charque darkens from cured red, with a little salt, to deep brown.
FRESH_MEAT = dict(colour=(140, 58, 46), strength=0.6, grains=3)
DONE_MEAT = dict(colour=(78, 40, 26), strength=0.9, grains=0)
# The style number the Lua gives a meat stack. It has its own tiles, so it isn't counted in FISH_STYLES.
MEAT_STYLE = FISH_STYLES
# A spot's tiles (0.4.76; ROADMAP section 12 item 7): four looks at three stages, then a rotten one a kind. Each look
# is drawn as today's painter draws a style (salt gutted draws as whole salt fish, a cold half as gutted fish); the
# stages are the painter's fresh, half way and dry.
RACK_LOOKS = ["SALT", "SALT_HALF", "GUTTED", "MEAT"]
RACK_LOOK_STYLES = [0, 4, 1, None]  # the painter's style a look draws as; None is the meat
RACK_STAGES = [0, 2, 4]
SPOT_TILES = len(RACK_LOOKS) * len(RACK_STAGES) + 3
ROTTEN_TILE = len(RACK_LOOKS) * len(RACK_STAGES)
# A rotted stack, by look, in ROTTEN_LOOKS' order: a grey-green cast, dark soft patches and pale mould. Its tiles are
# drawn from stage numbers past the meat's (ROTTEN_STAGE + look), as the Lua numbers the looks.
ROTTEN_LOOKS = ["SALT", "COLD", "MEAT"]
ROTTEN_STAGE = FISH_STAGES * FISH_STYLES + FISH_STAGES
ROTTEN_COLOURS = [((104, 110, 72), 0.72), ((116, 120, 90), 0.72), ((70, 74, 40), 0.85)]
ROT_SPOT, MOULD = (42, 46, 26, 255), (214, 220, 188, 255)
ROT_PIXELS_A_SPOT = 40  # one dark patch and one fleck of mould for about this many pixels of fish
# The vanilla meat icons hung as charque, picked at random for each spot like the fish.
HANGING_MEAT = [("BeefLoin", 0), ("Steak", 0), ("Venison", 0)]
MEAT_SCALE = 0.75
# The vanilla icons hung on a frame, picked at random for each spot, and which way to turn each.
HANGING_FISH = [("Fish_Walleye", 0), ("Fish_PerchYellow", 0), ("Fish_Sauger", 0)]  # bass icons are too curved to hang
HANGING_SCALE = 0.74
# Wide fish turn to blobs at a beam's size, so beams only hang the slim ones.
BEAM_FISH = [("Fish_Walleye", 0), ("Fish_Sauger", 0)]
TAIL_OVER_HOOK = 4
HOOK_INTO_FISH = 1 / 3
OUTLINE_SHADE, OUTLINE_DEPTH = 0.62, 3
SHADOW = (0, 0, 0, 110)


def fish_stage(stage, fresh=FRESH_FISH, done=DONE_FISH):
    """The tint for a drying stage, fading from pale and salty to brown, or to grey for cold drying."""
    amount = stage / (FISH_STAGES - 1)
    colour = tuple(int(a + (b - a) * amount) for a, b in zip(fresh["colour"], done["colour"]))
    strength = fresh["strength"] + (done["strength"] - fresh["strength"]) * amount
    grains = int(fresh["grains"] + (done["grains"] - fresh["grains"]) * amount)
    return colour, strength, grains


# Soaked fish never gets its colour back: it stays darker than fresh.
SOAKED_ICON, SOAKED_COLD_ICON = ((150, 118, 88), 0.5), ((142, 130, 110), 0.5)

# Fallback icons for fish from other mods: tint colour, tint strength, salt grains.
STAGES = {
    "SaltPackedFish": ((232, 232, 224), 0.3, 30),
    "SaltPressedFish": ((232, 228, 214), 0.5, 16),
    "SaltDriedFish": ((128, 84, 44), 0.5, 0),
    "SoakedSaltFish": SOAKED_ICON + (0,),
    "ColdDriedFish": ((176, 170, 150), 0.55, 0),
    "SoakedColdFish": SOAKED_COLD_ICON + (0,),
}
# Vanilla's fish icons, in the order of IconsForTexture. Salmon's is in the older UI.pack.
FISH_ICONS = ["FishFillet", "Salmon", "Fish_BassLargemouth", "Fish_BassSmallmouth", "Fish_BassSpotted", "Fish_BassStriped",
              "Fish_Walleye", "Fish_Sauger", "Fish_CrappieBlack", "Fish_CrappieWhite", "Fish_Bluegill", "Fish_SunfishRedear",
              "Fish_SunfishGreen", "Fish_CatfishBlue", "Fish_CatfishChannel", "Fish_CatfishFlathead", "Fish_Muskellunge",
              "Fish_BassWhite", "Fish_PerchYellow", "Fish_DrumFreshwater", "Fish_GarAlligator", "Fish_Paddlefish"]
OLD_PACK_ICONS = {"Salmon"}
OLD_PACK_MEAT = {"Steak"}
# Copies of those icons for five stages: prefix, tint colour, tint strength, salt grains.
FLESH, SPINE, HEAD_RED = (232, 176, 164, 255), (120, 44, 48, 255), (150, 30, 34, 255)
HALF_FLESH, HALF_FLESH_WIDTH, HALF_FLESH_HEIGHT = (214, 96, 92), 0.3, 0.32
# Slightly bigger than a fillet's 0.3. FishHalfGround in the item script must match.
HALF_MODEL_SCALE = 0.36
HALF_ICON_SKIN = 2
# Tails and fins too thick to be told from the body, in the same form as HEAD_CUTS. They keep their skin.
SKIN_CUTS = {
    "Fish_Sauger": [(20, 25, 26, 17, 29, 25)],
    "Fish_Muskellunge": [(16, 2, 16, 12, 10, 4)],
    "Fish_CatfishBlue": [(16, 14, 30, 14, 15, 3)],
    "Fish_CatfishChannel": [(16, 14, 30, 14, 14, 3)],
    "Fish_CatfishFlathead": [(16, 14, 30, 14, 15, 3)],
    "Fish_CrappieBlack": [(20, 27, 27, 19, 27, 29), (24, 5, 27, 16, 29, 10)],
}
# The largest a Fish Head's art may be in its icon.
HEAD_ICON_FIT = 28
# The Fish Head icon's cut face, from the outside in, and how dark the gill-cover line is.
HEAD_CUT_RIM, HEAD_CUT_MEAT, HEAD_CUT_BONE = (70, 18, 22, 255), (176, 58, 60, 255), (236, 226, 206, 255)
HEAD_GILL_SHADE = 0.55
# Where the head comes off each vanilla icon: two points on the cut, and a point on the head.
HEAD_CUTS = {
    "Fish_BassLargemouth": (13, 3, 10, 15, 4, 8), "Fish_BassSmallmouth": (13, 3, 10, 15, 4, 8),
    "Fish_BassSpotted": (13, 3, 10, 15, 4, 8), "Fish_BassStriped": (13, 3, 10, 15, 4, 8),
    "Fish_BassWhite": (13, 3, 10, 15, 4, 8), "Fish_Walleye": (11, 3, 3, 11, 2, 2), "Fish_Sauger": (11, 4, 3, 12, 2, 2),
    "Fish_CrappieBlack": (11, 1, 8, 18, 2, 8), "Fish_CrappieWhite": (12, 2, 4, 14, 2, 4), "Fish_Bluegill": (10, 1, 7, 17, 3, 6),
    "Fish_SunfishRedear": (10, 2, 6, 16, 2, 8), "Fish_SunfishGreen": (12, 2, 6, 18, 3, 8), "Fish_PerchYellow": (10, 1, 5, 14, 2, 3),
    "Fish_DrumFreshwater": (10, 1, 5, 15, 2, 4), "Fish_CatfishBlue": (10, 19, 14, 30, 3, 26), "Fish_CatfishChannel": (10, 19, 14, 30, 3, 26),
    "Fish_CatfishFlathead": (11, 20, 13, 30, 3, 27), "Fish_Muskellunge": (11, 19, 12, 30, 2, 25),
    "Fish_GarAlligator": (15, 20, 17, 31, 2, 28), "Fish_Paddlefish": (14, 20, 15, 31, 2, 28),
}
ICON_STAGES = [("Pressed", (232, 228, 214), 0.5, 16), ("Dried", (128, 84, 44), 0.5, 0), ("Cold", (176, 170, 150), 0.55, 0),
               ("Soaked",) + SOAKED_ICON + (0,), ("SoakedCold",) + SOAKED_COLD_ICON + (0,)]
MODEL_TINTS = {
    "SaltPackedFishModel": ((222, 222, 214), 0.75),
    "SaltPressedFishModel": ((190, 182, 156), 0.6),
    "SaltDriedFishModel": ((140, 96, 54), 0.7),
    "ColdDriedFishModel": ((176, 170, 150), 0.7),
    "SoakedFishModel": SOAKED_ICON[:1] + (0.65,),
}
# Each stage's model for a species is the vanilla fish with its texture repainted. Both sides of a
# fish share one area of the texture, head up, so anything painted shows on both.
MODEL_PREFIXES = {"Packed": ((222, 222, 214), 0.6), "Pressed": ((190, 182, 156), 0.5), "Dried": ((140, 96, 54), 0.6), "Cold": ((176, 170, 150), 0.65),
                  "Soaked": SOAKED_ICON[:1] + (0.55,), "SoakedCold": SOAKED_COLD_ICON[:1] + (0.55,)}
SALT_MODEL_PREFIXES = ["Packed", "Pressed", "Dried", "Soaked"]  # cold stages are already gutted
# The vanilla items behind FISH_ICONS, past the fillet and salmon, which have no fish model to copy.
FISH_ITEMS = dict(zip(FISH_ICONS[2:], ["LargemouthBass", "SmallmouthBass", "SpottedBass", "StripedBass", "Walleye", "Sauger", "BlackCrappie",
                                       "WhiteCrappie", "Bluegill", "RedearSunfish", "GreenSunfish", "BlueCatfish", "ChannelCatfish",
                                       "FlatheadCatfish", "Muskellunge", "WhiteBass", "YellowPerch", "FreshwaterDrum", "AligatorGar", "Paddlefish"]))


def station_props(custom, group, facing, weight):
    return [("BlocksPlacement", ""), ("CustomName", custom), ("Facing", facing), ("GroupName", group), ("IsMoveAble", ""), ("PickUpWeight", weight), ("solidtrans", "")]


def spot_index(face_index, slot, tile, first, slots):
    """A rack's hanging tile: hangingSprite in TraditionalPreservationFishMeatWorld.lua numbers them the same way."""
    return first + (tile * slots + slot) * len(FACES) + face_index


def spot_code(tile):
    """The painter's stage code for a spot's tile: a look at a stage, or a kind's rotten look."""
    if tile >= ROTTEN_TILE:
        return ROTTEN_STAGE + tile - ROTTEN_TILE
    look, stage = divmod(tile, len(RACK_STAGES))
    style = RACK_LOOK_STYLES[look]
    first = FISH_STAGES * FISH_STYLES if style is None else style * FISH_STAGES
    return first + RACK_STAGES[stage]


RACKS = [(FRAME_HANG, len(SLOTS)), (MEDIUM_HANG, 4), (LARGE_HANG, 2)]


TILE_PROPS = {}
TILE_PROPS[PALLET] = [("BlocksPlacement", ""), ("CanScrap", ""), ("container", "stockfishpallet"), ("ContainerCapacity", "20"),
                      ("CustomName", "Pallet"), ("GroupName", "Stockfish"), ("IsLow", ""), ("IsMoveAble", ""),
                      ("Material", "Wood"), ("Material2", "Nails"), ("PickUpWeight", "50"), ("ScrapSize", "Small")]
for level in range(len(PALLET_LEVELS)):
    TILE_PROPS[PALLET_STACK + level] = []
for face_index, face in enumerate(FACES):
    TILE_PROPS[TUB_FILLED + face_index] = [("Facing", face)]
    for meat_index in range(len(TUB_MEATS)):
        TILE_PROPS[TUB_MEAT + meat_index * len(FACES) + face_index] = [("Facing", face)]
    for first, slots in RACKS:
        for slot in range(slots):
            for tile in range(SPOT_TILES):
                TILE_PROPS[spot_index(face_index, slot, tile, first, slots)] = [("Facing", face)]


def new_layer():
    return pzart.new_layer(SS)


def scaled(points):
    return [(x * SS, y * SS) for x, y in points]


def ellipse(draw, cx, cy, rx, ry, fill):
    draw.ellipse([(cx - rx) * SS, (cy - ry) * SS, (cx + rx) * SS, (cy + ry) * SS], fill=fill)


def ring_point(cy, rx, angle):
    return (FOOT[0] + rx * math.cos(angle), cy + rx * SQUASH * math.sin(angle))


def weather(tile, seed, depth, streaks=False):
    """Mottles a finished tile with dirt and grain, and water stains running down it when streaks is set.
    Vanilla art is hand painted and never flat, so everything goes through this."""
    return pzart.weather(tile, random.Random(seed * 31 + 7), depth, streaks)


def clipped(art, mask):
    """Keeps only the part of a layer inside mask. Pasting straight onto art would also copy its clear pixels."""
    result = Image.new("RGBA", art.size, (0, 0, 0, 0))
    result.paste(art, (0, 0), mask)
    return result


def paint_buried_fish(draw, x, y, length, angle):
    """One fish lying in the salt, seen from above, with a tail at one end."""
    along = (math.cos(angle), math.sin(angle) * SQUASH)
    across = (-math.sin(angle), math.cos(angle) * SQUASH)
    at = lambda u, v: (x + along[0] * u + across[0] * v, y + along[1] * u + across[1] * v)
    half = length / 2
    body = []
    for i in range(17):
        t = i / 16
        width = length * 0.3 * math.sin(math.pi * t ** 0.8)
        body.append(at(-half + length * t, width))
    for i in range(16, -1, -1):
        t = i / 16
        width = length * 0.3 * math.sin(math.pi * t ** 0.8)
        body.append(at(-half + length * t, -width))
    tail = [at(-half + 1, 0), at(-half - length * 0.22, length * 0.24), at(-half - length * 0.12, 0), at(-half - length * 0.22, -length * 0.24)]
    draw.polygon(scaled(tail), fill=BURIED_FISH_BACK + (255,))
    draw.polygon(scaled(body), fill=BURIED_FISH + (255,))
    ridge = [at(-half + length * t, -length * 0.05) for t in (0.1, 0.5, 0.9)]
    draw.line(scaled(ridge), fill=BURIED_FISH_BACK + (255,), width=int(2.4 * SS))


def lying_axes(x, y, angle):
    """A point on something lying flat in the tub: u along it, v across."""
    along = (math.cos(angle), math.sin(angle) * SQUASH)
    across = (-math.sin(angle), math.cos(angle) * SQUASH)
    return lambda u, v: (x + along[0] * u + across[0] * v, y + along[1] * u + across[1] * v)


def paint_buried_cut(draw, rng, x, y, length, angle, tones):
    """One raw cut lying in the salt, seen from above: a rounded slab with a dark edge and its fat along one side."""
    lean, edge, fat = tones
    at = lying_axes(x, y, angle)
    half, width = length / 2, length * 0.34
    wobble = [rng.uniform(0.9, 1.1) for _ in range(8)]

    def outline(grow, v_from=-1.0):
        points = []
        for i in range(32):
            t = i / 32 * math.tau
            # A squared-off oval, uneven round its edge.
            c, s = math.cos(t), math.sin(t)
            r = wobble[i // 4] * 0.5 + wobble[(i // 4 + 1) % 8] * 0.5
            u = (half + grow) * r * math.copysign(abs(c) ** 0.6, c)
            v = (width + grow) * r * math.copysign(abs(s) ** 0.6, s)
            points.append(at(u, max(v, (width + grow) * v_from)))
        return points

    draw.polygon(scaled(outline(1.0)), fill=edge + (255,))
    draw.polygon(scaled(outline(0.0)), fill=fat + (255,))
    draw.polygon(scaled(outline(-0.4, -0.62)), fill=lean + (255,))
    seam = [at(-half * 0.55, width * 0.2), at(0, width * 0.05), at(half * 0.5, width * 0.3)]
    draw.line(scaled(seam), fill=tint(lean, 0.82), width=int(1.4 * SS))


def paint_buried_leg(draw, x, y, length, angle):
    """A raw Leg of Pork lying in the salt: the round of it at one end with the cut face showing, narrowing to the
    shank and the bone's knob."""
    at = lying_axes(x, y, angle)
    half = length / 2
    lean, edge, fat = BURIED_CUTS["pork"]

    def outline(grow):
        side = []
        for i in range(21):
            t = i / 20
            side.append((-half + length * t, (length * 0.3 + grow) * math.sin(math.pi * t ** 0.55) + length * 0.035 * t))
        return [at(u, v) for u, v in side] + [at(u, -v) for u, v in reversed(side)]

    draw.polygon(scaled(outline(1.0)), fill=BURIED_LEG_EDGE + (255,))
    draw.polygon(scaled(outline(0.0)), fill=BURIED_LEG_SKIN + (255,))
    fold = [at(-half * 0.1, length * 0.16), at(half * 0.35, length * 0.07), at(half * 0.8, length * 0.03)]
    draw.line(scaled(fold), fill=tint(BURIED_LEG_SKIN, 0.86), width=int(1.6 * SS))
    # The cut face at the thick end: fat round the lean, and the bone in it.
    for size, colour in ((1.0, edge), (0.86, fat), (0.66, lean)):
        face = [at(-half * 0.58 + length * 0.13 * size * math.cos(i / 16 * math.pi),
                   length * 0.2 * size * math.sin(i / 16 * math.pi)) for i in range(32)]
        draw.polygon(scaled(face), fill=colour + (255,))
    bone = at(-half * 0.58, 0)
    ellipse(draw, bone[0], bone[1], 1.6, 1.2, HAM_BONE + (255,))
    knob = at(half + 1.0, 0)
    ellipse(draw, knob[0], knob[1], 2.6, 2.0, BURIED_LEG_EDGE + (255,))
    ellipse(draw, knob[0], knob[1], 1.9, 1.4, HAM_BONE + (255,))


def tub_meat_index(meat, face_index):
    return TUB_MEAT + TUB_MEATS.index(meat) * len(FACES) + face_index


def salt_layer(seed, fish=False, meat=None):
    """TP Core's bed of salt in the tub (its tools/salting_tub_tiles.py), the top layer of fish showing through it, or
    the meat's: cuts ("meat", "pork") or one "leg"."""
    def contents(draw, rng, cy):
        if fish:
            for x, y, length, angle in BURIED_FISH_SPOTS:
                paint_buried_fish(draw, FOOT[0] + x, cy + y, length, angle + rng.uniform(-0.15, 0.15))
        if meat == "leg":
            x, y, length, angle = BURIED_LEG
            paint_buried_leg(draw, FOOT[0] + x, cy + y, length, angle + rng.uniform(-0.1, 0.1))
        elif meat:
            for x, y, length, angle in BURIED_CUT_SPOTS:
                paint_buried_cut(draw, rng, FOOT[0] + x, cy + y, length, angle + rng.uniform(-0.15, 0.15), BURIED_CUTS[meat])
    return salting_tub.salt_layer(seed, contents if fish or meat else None)


def long_axis(icon):
    """The angle in degrees of the longest line through an icon's solid pixels."""
    solid = [(x, y) for x in range(icon.width) for y in range(icon.height) if icon.getpixel((x, y))[3] > 128]
    mean_x = sum(x for x, _ in solid) / len(solid)
    mean_y = sum(y for _, y in solid) / len(solid)
    xx = sum((x - mean_x) ** 2 for x, _ in solid)
    yy = sum((y - mean_y) ** 2 for _, y in solid)
    xy = sum((x - mean_x) * (y - mean_y) for x, y in solid)
    return math.degrees(0.5 * math.atan2(2 * xy, xx - yy))


def hanging_icon(icon, turn, scale=1.0):
    """Stands a vanilla fish icon on end, tail up. turn is 0 or 180, depending which way its head points."""
    big = icon.resize((icon.width * 4, icon.height * 4), Image.NEAREST)
    upright = big.rotate(long_axis(icon) + 90 + turn, resample=Image.BICUBIC, expand=True)
    upright = upright.crop(upright.getbbox())
    size = HANGING_SCALE * scale / 4
    return upright.resize((max(1, round(upright.width * size)), max(1, round(upright.height * size))), Image.LANCZOS)


def fish_spot(face, slot):
    rail_z, t = SLOTS[slot]
    along = -FRAME_HALF_LENGTH + 2 * FRAME_HALF_LENGTH * t
    return rail_point(face, along, 0.0, rail_z)


def paint_fish_tile(icons, face, slot, stage):
    layer = new_layer()
    x, y = fish_spot(face, slot)
    ImageDraw.Draw(layer).line(scaled([(x, y), (x, y + TWINE_DROP)]), fill=TWINE + (255,), width=SS // 2 + 1)
    tile = shrink(layer)

    fish = hanging_fish(icons, face, slot, stage)
    tile.alpha_composite(fish, (round(x - fish.width / 2), round(y + TWINE_DROP - 2)))
    return weather(tile, slot * 5 + stage + 90, FISH_WEATHER)


def hanging_meat(icons, face, slot, stage, scale=1.0):
    """A cut of charque for a spot, at one drying stage."""
    name, turn = random.Random(f"meat{face}{slot}").choice(HANGING_MEAT)
    colour, strength, grains = fish_stage(stage, FRESH_MEAT, DONE_MEAT)
    return stage_icon(hanging_icon(icons[f"Item_{name}"], turn, scale * MEAT_SCALE), colour, strength, grains, slot * 5 + stage)


def rotten_piece(icons, face, slot, look, scale=1.0, choices=HANGING_FISH):
    """A rotted piece for a spot, of one of ROTTEN_LOOKS: a whole fish, a gutted one or a cut of meat, the same as
    hangs there while it dries."""
    if ROTTEN_LOOKS[look] == "MEAT":
        name, turn = random.Random(f"meat{face}{slot}").choice(HANGING_MEAT)
        piece = hanging_icon(icons[f"Item_{name}"], turn, scale * MEAT_SCALE)
    else:
        name, turn = random.Random(f"{face}{slot}").choice(choices)
        icon = icons[f"Item_{name}"]
        if ROTTEN_LOOKS[look] == "COLD":
            icon = headless_icon(icon, name)
        piece = hanging_icon(icon, turn, scale)
    colour, amount = ROTTEN_COLOURS[look]
    result = recolour_texture(piece, colour, amount)
    rng = random.Random(f"rot{face}{slot}{look}")
    solid = [(x, y) for x in range(result.width) for y in range(result.height) if result.getpixel((x, y))[3] > 200]
    spots = max(2, len(solid) // ROT_PIXELS_A_SPOT)
    for x, y in rng.sample(solid, min(spots, len(solid))):
        for dx, dy in ((0, 0), (1, 0), (0, 1)):
            if (x + dx, y + dy) in solid:
                result.putpixel((x + dx, y + dy), ROT_SPOT)
    for x, y in rng.sample(solid, min(spots, len(solid))):
        result.putpixel((x, y), MOULD)
    return result


def hanging_fish(icons, face, slot, stage, scale=1.0, choices=HANGING_FISH):
    """A fish for a spot. stage carries its style, as in the tile numbers; the meat style has a stage only, and a
    rotted stack a look (ROTTEN_STAGE on)."""
    if stage >= ROTTEN_STAGE:
        return rotten_piece(icons, face, slot, stage - ROTTEN_STAGE, scale, choices)
    if stage >= FISH_STAGES * FISH_STYLES:
        return hanging_meat(icons, face, slot, stage - FISH_STAGES * FISH_STYLES, scale)
    name, turn = random.Random(f"{face}{slot}").choice(choices)
    style, stage = divmod(stage, FISH_STAGES)
    icon = icons[f"Item_{name}"]
    if style in GUTTED_STYLES:
        icon = headless_icon(icon, name)
    elif style in HALF_STYLES:
        icon = half_icon(icon, name)
    colour, strength, grains = fish_stage(stage, FRESH_COLD_FISH, DONE_COLD_FISH) if style in COLD_STYLES else fish_stage(stage)
    return stage_icon(hanging_icon(icon, turn, scale), colour, strength, grains, slot * 5 + stage)


def soften_outline(fish):
    """Enlarging a fish thickens its dark outline, so the edge takes the fish's own colour instead."""
    result = fish.copy()
    solid = [fish.getpixel((x, y))[:3] for x in range(fish.width) for y in range(fish.height) if fish.getpixel((x, y))[3] > 200]
    middle = sorted(solid, key=sum)[len(solid) // 2]
    edge = tuple(int(c * OUTLINE_SHADE) for c in middle)
    for (x, y), depth in edge_distances(fish).items():
        pixel = fish.getpixel((x, y))
        if depth <= OUTLINE_DEPTH and sum(pixel[:3]) < sum(edge) * 1.1:
            result.putpixel((x, y), edge + (pixel[3],))
    return result


def body_x(fish):
    """The middle of a hanging fish's body, leaving out its thin fins and tail, for equal margins each side of the hook."""
    distances = edge_distances(fish)
    deepest = max(distances.values())
    body = [x for (x, _), depth in distances.items() if depth >= deepest * 0.5]
    return (min(body) + max(body) + 1) / 2


def front_post_mask(face, half, top, radius):
    """Everything but the post nearest the viewer. Hanging fish are layered over the station, so this keeps them behind it."""
    along = max([-half, half], key=lambda end: rail_point(face, end)[1])
    mask = Image.new("L", (TILE_W * SS, TILE_H * SS), 255)
    ImageDraw.Draw(mask).line(scaled([rail_point(face, along), rail_point(face, along, 0.0, top + 8)]), fill=0, width=int(radius * 2 * SS))
    return mask.resize((TILE_W, TILE_H), Image.LANCZOS)


def paint_hook_fish_tile(icons, face, slot, stage, point, size, scale, post_mask):
    """A fish on a beam's hook, bigger than a frame's, with no twine."""
    tile = Image.new("RGBA", (TILE_W, TILE_H), (0, 0, 0, 0))
    fish = soften_outline(hanging_fish(icons, face, slot, stage, scale, BEAM_FISH))
    x, y = hook_tip(point, size)
    top = round(y - TAIL_OVER_HOOK * scale)
    # The fish stays where it was, and only the hook moves.
    tile.alpha_composite(fish, (round(x - HOOK_SHIFT * scale - body_x(fish)), top))
    tile = weather(tile, slot * 5 + stage + 190, FISH_WEATHER)
    # The hook goes back on top, a third of the way into the fish.
    hook = new_layer()
    paint_hook(ImageDraw.Draw(hook), point, top + fish.height * HOOK_INTO_FISH)
    tile.alpha_composite(shrink(hook))
    tile.putalpha(ImageChops.multiply(tile.getchannel("A"), post_mask))
    return tile


def recolour_texture(image, colour, amount):
    """Pulls a texture towards one colour, keeping its light and dark."""
    image = image.convert("RGBA")
    grey = image.convert("L")
    channels = [grey.point(lambda value, c=c: min(255, int(c * (0.55 + value / 255 * 0.7)))) for c in colour]
    tinted = Image.merge("RGBA", channels + [image.getchannel("A")])
    return Image.blend(image, tinted, amount)


def stage_icon(icon, colour, amount, grains, seed):
    """A vanilla icon tinted for a stage, with salt grains scattered over the fish."""
    result = recolour_texture(icon, colour, amount)
    rng = random.Random(seed)
    solid = [(x, y) for x in range(result.width) for y in range(result.height) if result.getpixel((x, y))[3] > 200]
    for x, y in rng.sample(solid, min(grains, len(solid))):
        result.putpixel((x, y), SALT_GRAIN)
    return result


def skin_colours(fish):
    """The fish's own colours, dark to light, leaving out its outline."""
    fish = fish.convert("RGBA")
    pixels = sorted((fish.getpixel((x, y)) for x in range(fish.width) for y in range(fish.height) if fish.getpixel((x, y))[3] > 200), key=sum)
    return [pixels[int(len(pixels) * share)][:3] + (255,) for share in (0.3, 0.55, 0.8)]


def paint_scales(image, solid, colours):
    """Scales in a diamond pattern over the given pixels, keeping the image's outline."""
    for x, y in solid:
        image.putpixel((x, y), colours[0] if (x + y) % 4 == 0 or (x - y) % 4 == 0 else colours[1 + (x // 2 + y // 2) % 2])


def largest_part(image):
    """Clears everything but the biggest connected piece, so a cut leaves no stray pixels."""
    seen, best = set(), []
    for start in ((x, y) for x in range(image.width) for y in range(image.height)):
        if start in seen or image.getpixel(start)[3] == 0:
            continue
        part, queue = [], [start]
        seen.add(start)
        while queue:
            x, y = queue.pop()
            part.append((x, y))
            for near in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= near[0] < image.width and 0 <= near[1] < image.height and near not in seen and image.getpixel(near)[3] > 0:
                    seen.add(near)
                    queue.append(near)
        best = max(best, part, key=len)
    keep = set(best)
    for x in range(image.width):
        for y in range(image.height):
            if (x, y) not in keep:
                image.putpixel((x, y), (0, 0, 0, 0))


def beyond_cut(image, cut):
    """The pixels joined to a point on one side of a cut: two points on the line, then the point."""
    x1, y1, x2, y2, start_x, start_y = cut
    length = math.hypot(x2 - x1, y2 - y1)

    def distance(x, y):
        return ((x2 - x1) * (y - y1) - (y2 - y1) * (x - x1)) / length

    side = 1 if distance(start_x, start_y) > 0 else -1
    found, queue = {(start_x, start_y)}, [(start_x, start_y)]
    while queue:
        x, y = queue.pop()
        for near in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if near not in found and 0 <= near[0] < image.width and 0 <= near[1] < image.height \
                    and image.getpixel(near)[3] > 0 and distance(*near) * side > 0:
                found.add(near)
                queue.append(near)
    return found


def headless_icon(icon, name):
    """A vanilla fish with its head cut off and the flesh showing at the cut. Fish with no head stay as they are."""
    result = icon.convert("RGBA").copy()
    if name not in HEAD_CUTS:
        return result
    # Spreading from the head up to the cut leaves alone a tail curling round to the same side.
    head = beyond_cut(result, HEAD_CUTS[name])
    for x, y in head:
        result.putpixel((x, y), (0, 0, 0, 0))
    for x in range(result.width):
        for y in range(result.height):
            beside_head = any((x + dx, y + dy) in head for dx in (-2, -1, 0, 1, 2) for dy in (-2, -1, 0, 1, 2))
            if beside_head and (x, y) not in head and result.getpixel((x, y))[3] > 200:
                result.putpixel((x, y), FLESH)
    largest_part(result)
    return result


def shade_head_cut(art):
    """Gives the cut face depth: a dark rim where it meets the air, red meat inside that, paler flesh and a
    bone at the middle, and a dark gill-cover line where the skin meets the cut."""
    flesh = {(x, y) for x in range(art.width) for y in range(art.height) if art.getpixel((x, y)) == FLESH}
    skin = {(x, y) for x in range(art.width) for y in range(art.height) if art.getpixel((x, y))[3] > 0} - flesh
    def near(x, y):
        return ((x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy)
    rim = {pixel for pixel in flesh if any(other not in flesh and other not in skin for other in near(*pixel))}
    meat = {pixel for pixel in flesh - rim if any(other in rim for other in near(*pixel))}
    for pixel in skin:
        if any(other in flesh for other in near(*pixel)):
            art.putpixel(pixel, tuple(int(c * HEAD_GILL_SHADE) for c in art.getpixel(pixel)[:3]) + (255,))
    for pixel in rim:
        art.putpixel(pixel, HEAD_CUT_RIM)
    for pixel in meat:
        art.putpixel(pixel, HEAD_CUT_MEAT)
    inner = sorted(flesh - rim - meat)
    if inner:
        cx = sum(x for x, _ in inner) / len(inner)
        cy = sum(y for _, y in inner) / len(inner)
        bone = min(inner, key=lambda p: (p[0] - cx) ** 2 + (p[1] - cy) ** 2)
        art.putpixel(bone, HEAD_CUT_BONE)


def head_icon(icon, name):
    """The head a Gutted Fish loses, with the flesh showing at the cut."""
    source = icon.convert("RGBA")
    head = beyond_cut(source, HEAD_CUTS[name])
    result = Image.new("RGBA", source.size, (0, 0, 0, 0))
    for x, y in head:
        beside_body = any((x + dx, y + dy) not in head and 0 <= x + dx < source.width and 0 <= y + dy < source.height
                          and source.getpixel((x + dx, y + dy))[3] > 200 for dx in (-1, 0, 1) for dy in (-1, 0, 1))
        result.putpixel((x, y), FLESH if beside_body and source.getpixel((x, y))[3] > 200 else source.getpixel((x, y)))
    largest_part(result)
    # Centred, and doubled when that still fits, as a head alone is small for an icon.
    art = result.crop(result.getbbox())
    if max(art.size) * 2 <= HEAD_ICON_FIT:
        art = art.resize((art.width * 2, art.height * 2), Image.NEAREST)
    shade_head_cut(art)
    centred = Image.new("RGBA", source.size, (0, 0, 0, 0))
    centred.alpha_composite(art, ((source.width - art.width) // 2, (source.height - art.height) // 2))
    return centred


def edge_distances(image):
    """How many pixels each solid pixel is from the edge of the art."""
    solid = {(x, y) for x in range(image.width) for y in range(image.height) if image.getpixel((x, y))[3] > 200}
    distances, ring, depth = {}, solid, 0
    while ring:
        depth += 1
        inner = {(x, y) for x, y in ring if all(near in ring for near in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))}
        distances.update({pixel: depth for pixel in ring - inner})
        ring = inner
    return distances


def half_icon(icon, name):
    """A headless fish split open: red flesh and a backbone down the body, its fins, tail and edge left as they are."""
    result = headless_icon(icon, name)
    distances = edge_distances(result)
    # The thick middle of the fish, grown back out, leaves the thin fins and tail out of it.
    core_depth = max(HALF_ICON_SKIN + 1, round(max(distances.values()) * 0.6))
    core = [pixel for pixel, depth in distances.items() if depth >= core_depth]
    reach = core_depth - HALF_ICON_SKIN + 1
    body = {(x, y) for (x, y), depth in distances.items() if depth >= HALF_ICON_SKIN
            and any(abs(x - cx) + abs(y - cy) <= reach for cx, cy in core)}
    for cut in SKIN_CUTS.get(name, ()):
        body -= beyond_cut(result, cut)
    for x, y in body:
        light = 0.8 + sum(result.getpixel((x, y))[:3]) / 765 * 0.4
        result.putpixel((x, y), tuple(min(255, int(c * light)) for c in HALF_FLESH) + (255,))
    for (x, y) in body.intersection(core):
        neighbours = [distances.get((x + dx, y + dy), 0) for dx in (-1, 0, 1) for dy in (-1, 0, 1)]
        if distances[(x, y)] >= max(neighbours) and (x + y) % 3:
            result.putpixel((x, y), SPINE)
    return result


def half_model_texture(fillet, fish):
    """The fillet's texture with redder flesh and that fish's skin around it, so the edges and back show scales."""
    result = recolour_texture(fillet, HALF_FLESH, 0.55)
    width, height = result.size
    skin = [(x, y) for x in range(width) for y in range(height)
            if ((x - width / 2) / (width * HALF_FLESH_WIDTH)) ** 2 + ((y - height * 0.38) / (height * HALF_FLESH_HEIGHT)) ** 2 > 1]
    paint_scales(result, skin, skin_colours(fish))
    return result


def body_pixels(texture):
    """The fish's body in its texture, as (x, y, how far down, how far across) for each pixel."""
    width, height = texture.size
    for x in range(width):
        for y in range(height):
            across, down = x / width, y / height
            if ((across - 0.5) / 0.3) ** 2 + ((down - 0.4) / 0.4) ** 2 < 1:
                yield x, y, down, across


def blend(pixel, colour, amount):
    return tuple(int(a + (b - a) * amount) for a, b in zip(pixel[:3], colour[:3])) + (255,)


def gutted_texture(texture, seed):
    """Pink along the belly where it was opened, and a head flecked with red where it came off."""
    result = texture.convert("RGBA").copy()
    rng = random.Random(seed)
    for x, y, down, across in body_pixels(result):
        if down < 0.2:
            result.putpixel((x, y), blend(result.getpixel((x, y)), HEAD_RED, 0.85) if rng.random() < 0.35 else blend(result.getpixel((x, y)), FLESH, 0.75))
        elif across < 0.44 and down < 0.68:
            result.putpixel((x, y), blend(result.getpixel((x, y)), FLESH, 0.85))
    return result


def vanilla_ground_models(game):
    """The ground model block of each fish, by icon name."""
    items = (game / "media/scripts/generated/items/food.txt").read_text()
    models = (game / "media/scripts/generated/models_fish.txt").read_text()
    blocks = {}
    for icon, item in FISH_ITEMS.items():
        body = re.search(rf"\n    item {item}\n    \{{(.*?)\n    \}}", items, re.S).group(1)
        name = re.search(r"WorldStaticModel = (\w+)", body).group(1)
        blocks[icon] = re.search(rf"    model {name}\n    \{{.*?\n    \}}\n", models, re.S).group(0)
    return blocks


def write_fish_models(media, game):
    """A repainted model for each species at each stage, picked by each item's WorldStaticModelsByIndex. Halves use the fillet mesh."""
    folder = media / "textures" / "FishModels"
    folder.mkdir(exist_ok=True)
    icons = read_icons(game)
    fillet = Image.open(game / "media/textures/WorldItems/FishFillet.png")
    blocks = vanilla_ground_models(game)
    lines = ["/* Written by tools/build_tileset.py. */", "module TraditionalPreservationFishMeat", "{"]
    for index, (icon, block) in enumerate(blocks.items()):
        path = re.search(r"texture = (\S+?),", block).group(1)
        source = Image.open(game / f"media/textures/{path}.png").convert("RGBA")
        gutted = gutted_texture(source, index)
        textures = {prefix: recolour_texture(source, colour, amount) for prefix, (colour, amount) in MODEL_PREFIXES.items()}
        textures["Cold"] = recolour_texture(gutted, *MODEL_PREFIXES["Cold"])
        textures["SoakedCold"] = recolour_texture(gutted, *MODEL_PREFIXES["SoakedCold"])
        textures["Gutted"] = gutted
        for prefix in SALT_MODEL_PREFIXES:
            textures[prefix + "Gutted"] = recolour_texture(gutted, *MODEL_PREFIXES[prefix])
        for prefix, texture in textures.items():
            texture.save(folder / f"{prefix}_{icon}.png")
            model = re.sub(r"model \w+", f"model {prefix}_{icon}", block, count=1)
            lines.append(re.sub(r"texture = \S+?,", f"texture = FishModels/{prefix}_{icon},", model, count=1).rstrip())
        half = half_model_texture(fillet, icons[f"Item_{icon}"])
        halves = {"Half": half}
        for prefix, tint_values in MODEL_PREFIXES.items():
            halves[prefix + "Half"] = recolour_texture(half, *tint_values)
        for prefix, texture in halves.items():
            texture.save(folder / f"{prefix}_{icon}.png")
            lines += [f"    model {prefix}_{icon}", "    {", "        mesh = WorldItems/FishFillet,", f"        texture = FishModels/{prefix}_{icon},", f"        scale = {HALF_MODEL_SCALE},", "    }"]
    lines.append("}")
    (media / "scripts" / f"{NAME_TITLE}_models.txt").write_text("\n".join(lines) + "\n")


def read_icons(game):
    packs = game / "media/texturepacks"
    icons = pzart.extract_sprites(packs / "UI2.pack", {f"Item_{icon}" for icon in FISH_ICONS if icon not in OLD_PACK_ICONS} | {"Item_Boulder"})
    for icon in OLD_PACK_ICONS:
        icons[f"Item_{icon}"] = pzart.extract_old_sprite(packs / "UI.pack", f"Item_{icon}")
    icons.update(pzart.extract_sprites(packs / "UI2.pack", {f"Item_{name}" for name, _ in HANGING_MEAT if name not in OLD_PACK_MEAT}))
    for name in OLD_PACK_MEAT:
        icons[f"Item_{name}"] = pzart.extract_old_sprite(packs / "UI.pack", f"Item_{name}")
    return icons


def write_textures(folder, game):
    icons = read_icons(game)
    for name, (colour, amount, grains) in STAGES.items():
        source = headless_icon(icons["Item_Fish_Walleye"], "Fish_Walleye") if "Cold" in name else icons["Item_Fish_Walleye"]
        stage_icon(source, colour, amount, grains, len(name)).save(folder / f"Item_{name}.png")
    for index, icon in enumerate(FISH_ICONS):
        for prefix, colour, amount, grains in ICON_STAGES:
            source = headless_icon(icons[f"Item_{icon}"], icon) if "Cold" in prefix else icons[f"Item_{icon}"]
            stage_icon(source, colour, amount, grains, index).save(folder / f"Item_{prefix}_{icon}.png")
        for prefix, colour, amount, grains in ICON_STAGES + [("Packed",) + STAGES["SaltPackedFish"]]:
            for variant, source in (("Gutted", headless_icon(icons[f"Item_{icon}"], icon)), ("Half", half_icon(icons[f"Item_{icon}"], icon))):
                stage_icon(source, colour, amount, grains, index).save(folder / f"Item_{prefix}{variant}_{icon}.png")
    for icon in FISH_ICONS:
        half_icon(icons[f"Item_{icon}"], icon).save(folder / f"Item_Half_{icon}.png")
        headless_icon(icons[f"Item_{icon}"], icon).save(folder / f"Item_Gutted_{icon}.png")
    # One head for every species, the bass's as it reads best. It has no ground model, so it lies as its icon.
    head_icon(icons["Item_Fish_BassLargemouth"], "Fish_BassLargemouth").save(folder / "Item_FishHead.png")
    headless_icon(icons["Item_Fish_Walleye"], "Fish_Walleye").save(folder / "Item_GuttedFish.png")
    half_icon(icons["Item_Fish_Walleye"], "Fish_Walleye").save(folder / "Item_FishHalf.png")
    fillet = Image.open(game / "media/textures/WorldItems/FishFillet.png")
    half_model_texture(fillet, icons["Item_Fish_Walleye"]).save(folder / "FishHalfModel.png")
    for name, (colour, amount) in MODEL_TINTS.items():
        recolour_texture(fillet, colour, amount).save(folder / f"{name}.png")


def tile_name(index):
    sheet = max(n for n, start in enumerate(SHEET_STARTS) if index >= start)
    return f"{TILESETS[sheet]}_{index - SHEET_STARTS[sheet]}"


def stack_fish(icons, name, seed):
    """A gutted stockfish lying flat, neck down the image, sized for the floor canvas of stack_layer."""
    icon = headless_icon(icons[f"Item_{name}"], name)
    big = icon.resize((icon.width * 8, icon.height * 8), Image.NEAREST)
    upright = big.rotate(long_axis(icon) + 90, resample=Image.BICUBIC, expand=True)
    upright = upright.crop(upright.getbbox())
    colour, strength, grains = fish_stage(FISH_STAGES - 1, FRESH_COLD_FISH, DONE_COLD_FISH)
    return stage_icon(upright, colour, strength, grains, seed)


def stack_layer(icons, layer, canvas):
    """One layer of the stack on a flat canvas of the floor (canvas pixels a tile): two rows of fish, necks out and
    tails overlapping in the middle, turned a quarter each layer as real stacks are laid."""
    floor = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    rng = random.Random(f"stack{layer}")
    for side in (-1, 1):
        for across in STACK_ROW:
            fish = stack_fish(icons, rng.choice(STACK_FISH), layer * 11 + int(across * 100) + side)
            scale = STACK_FISH_LENGTH * canvas / fish.height
            fish = fish.resize((max(1, round(fish.width * scale)), max(1, round(fish.height * scale))), Image.LANCZOS)
            # Upright the neck points down the image (+y); turn it to point out along +x or -x, or +y or -y.
            along_x = layer % 2 == 0
            angle = (90 if side > 0 else -90) if along_x else (0 if side > 0 else 180)
            fish = fish.rotate(angle + rng.uniform(-6, 6), resample=Image.BICUBIC, expand=True)
            out = side * (STACK_HALF - STACK_FISH_LENGTH / 2) + rng.uniform(-0.02, 0.02)
            spread = across + rng.uniform(-0.03, 0.03)
            x, y = (out, spread) if along_x else (spread, out)
            floor.alpha_composite(fish, (round((x + 0.5) * canvas - fish.width / 2), round((y + 0.5) * canvas - fish.height / 2)))
    return floor


def to_tile(floor, z):
    """Lays a floor canvas (x and y from -0.5 to 0.5 tile) onto the supersampled tile, z pixels up."""
    canvas = floor.width
    f0, f1 = FOOT[0] * SS, (FOOT[1] - z) * SS
    hw, hh = pzart.DIAMOND_HALF_W * SS, pzart.DIAMOND_HALF_H * SS
    # u = (x + 0.5) canvas, with x - y = (X - f0) / hw and x + y = (Y - f1) / hh.
    a, b = canvas / (2 * hw), canvas / (2 * hh)
    coefficients = (a, b, canvas / 2 - a * f0 - b * f1, -a, b, canvas / 2 + a * f0 - b * f1)
    return floor.transform((TILE_W * SS, TILE_H * SS), Image.AFFINE, coefficients, resample=Image.BICUBIC)


def shaded(layer, amount):
    rgb = layer.convert("RGB").point(lambda v: int(v * amount))
    result = rgb.convert("RGBA")
    result.putalpha(layer.getchannel("A"))
    return result


def paint_pallet_stack(icons, layers):
    tile = new_layer()
    for layer in range(layers):
        floor = to_tile(stack_layer(icons, layer, 512), PALLET_TOP_Z + layer * STACK_LAYER_Z)
        light = STACK_BOTTOM_LIGHT + (1 - STACK_BOTTOM_LIGHT) * layer / max(1, PALLET_LEVELS[-1] - 1)
        # The layer's edge, a little below it, then the layer itself.
        edge = floor.transform(floor.size, Image.AFFINE, (1, 0, 0, 0, 1, -STACK_LAYER_Z * SS * 0.6))
        tile.alpha_composite(shaded(edge, STACK_SHADE * light))
        tile.alpha_composite(shaded(floor, light))
    return pzart.hard_edges(shrink(tile))


def glue_index(lot, state):
    return FIRST_GLUE + GLUE_STATES.index(state) * len(cloth_art.LOTS) + lot


def glue_slab(draw, corners, z, thick, colours, curl):
    """A thin flat sheet: its four corners in tiles, lifted z px, thick px; curl lifts the front corner (a dry one)."""
    top = [tuple(v * SS for v in pzart.project(x, y, z + (curl if i == 2 else 0))) for i, (x, y) in enumerate(corners)]
    side = [top[1], top[2], (top[2][0], top[2][1] + thick * SS), (top[1][0], top[1][1] + thick * SS)]
    front = [top[2], top[3], (top[3][0], top[3][1] + thick * SS), (top[2][0], top[2][1] + thick * SS)]
    draw.polygon(side, fill=colours["side"] + (255,))
    draw.polygon(front, fill=colours["edge"] + (255,))
    draw.polygon(top, fill=colours["top"] + (255,))


def draw_glue(lot, state):
    """A pot's glue on a lot of the cloth: two thin square sheets, the second half over the first. Wet ones gleam,
    dry ones are dark amber with a crack and a curled corner, gone off ones grey-green."""
    layer = pzart.new_layer(SS)
    d = ImageDraw.Draw(layer)
    colours = GLUE_SHEETS[state]
    lx, ly = cloth_art.lot_spot(lot)
    half = 0.065
    for ox, oy, z in [(-0.03, -0.03, 1.0), (0.03, 0.03, 1.8)]:
        x, y = lx + ox, ly + oy
        glue_slab(d, [(x - half, y - half), (x + half, y - half), (x + half, y + half), (x - half, y + half)], z, 0.9,
                  colours, 1.4 if state == "dry" else 0.0)
        cx, cy = (v * SS for v in pzart.project(x, y, z))
        if state == "wet":
            d.line([cx - 3 * SS, cy - 0.6 * SS, cx + 0.5 * SS, cy - 1.6 * SS], fill=colours["shine"] + (220,), width=SS)
        elif state == "dry":
            d.line([cx - 2 * SS, cy + 0.4 * SS, cx + 2.4 * SS, cy - 0.8 * SS], fill=colours["side"] + (255,), width=SS // 2)
        else:
            d.point([cx - SS, cy - SS], fill=colours["shine"] + (255,))
    return pzart.shrink(layer)


def glue_icon(kind):
    """A 32 px item icon, drawn at 4x: Glue Jelly, Glue Cake or Softened Glue (a cake soaking in a small tin)."""
    s = 4
    img = Image.new("RGBA", (ICON_SIZE * s, ICON_SIZE * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if kind == "GlueJelly":
        c = GLUE_SHEETS["wet"]
        d.rounded_rectangle([5 * s, 12 * s, 27 * s, 24 * s], radius=4 * s, fill=c["side"] + (255,))
        d.rounded_rectangle([5 * s, 9 * s, 27 * s, 21 * s], radius=4 * s, fill=c["top"] + (235,))
        d.line([9 * s, 12 * s, 18 * s, 11 * s], fill=c["shine"] + (255,), width=2 * s)
    elif kind == "GlueCake":
        c = GLUE_SHEETS["dry"]
        for dy, dx in [(6, 2), (0, 0)]:
            d.polygon([((6 + dx) * s, (14 + dy) * s), ((24 + dx) * s, (10 + dy) * s), ((27 + dx) * s, (13 + dy) * s),
                       ((9 + dx) * s, (17 + dy) * s)], fill=c["top"] + (255,))
            d.polygon([((9 + dx) * s, (17 + dy) * s), ((27 + dx) * s, (13 + dy) * s), ((27 + dx) * s, (15 + dy) * s),
                       ((9 + dx) * s, (19 + dy) * s)], fill=c["side"] + (255,))
        d.line([12 * s, 14 * s, 20 * s, 13 * s], fill=c["shine"] + (255,), width=s)
        d.line([15 * s, 12 * s, 17 * s, 15 * s], fill=c["side"] + (255,), width=s)
    else:
        d.ellipse([5 * s, 20 * s, 27 * s, 28 * s], fill=(120, 120, 124, 255))
        d.rectangle([5 * s, 14 * s, 27 * s, 24 * s], fill=(150, 150, 156, 255))
        d.ellipse([5 * s, 10 * s, 27 * s, 18 * s], fill=(176, 176, 182, 255))
        d.ellipse([7 * s, 11 * s, 25 * s, 17 * s], fill=(214, 172, 96, 255))
        d.polygon([(11 * s, 13 * s), (20 * s, 12 * s), (21 * s, 14 * s), (12 * s, 15 * s)], fill=GLUE_SHEETS["dry"]["top"] + (255,))
        d.line([9 * s, 13 * s, 13 * s, 12 * s], fill=(244, 222, 160, 255), width=s)
    return img.resize((ICON_SIZE, ICON_SIZE), Image.LANCZOS)


def build_tiles(game=GAME):
    icons = read_icons(game)
    tiles = {}
    for index, face in enumerate(FACES):
        tiles[TUB_FILLED + index] = weather(shrink(salt_layer(50 + index, fish=True)), 50 + index, SALT_WEATHER)
        for meat in TUB_MEATS:
            tiles[tub_meat_index(meat, index)] = weather(shrink(salt_layer(50 + index, meat=meat)), 50 + index, SALT_WEATHER)
        for slot in range(len(SLOTS)):
            for tile in range(SPOT_TILES):
                tiles[spot_index(index, slot, tile, FRAME_HANG, len(SLOTS))] = paint_fish_tile(icons, face, slot, spot_code(tile))
        medium_mask = front_post_mask(face, MEDIUM_HALF_LENGTH, MEDIUM_BEAM_Z, POST_RADIUS)
        large_mask = front_post_mask(face, LARGE_HALF_LENGTH, LARGE_BEAM_Z, LARGE_POST_RADIUS)
        for first, hooks, size, scale, mask in ((MEDIUM_HANG, medium_hooks(face), MEDIUM_HOOK_SIZE, MEDIUM_FISH_SCALE, medium_mask),
                                                (LARGE_HANG, large_hooks(face), LARGE_HOOK_SIZE, LARGE_FISH_SCALE, large_mask)):
            for slot, point in enumerate(hooks):
                for tile in range(SPOT_TILES):
                    tiles[spot_index(index, slot, tile, first, len(hooks))] = paint_hook_fish_tile(
                        icons, face, slot, spot_code(tile), point, size, scale, mask)
    tiles[PALLET] = pzart.extract_sprites(game / "media/texturepacks/Tiles2x.pack", {PALLET_SPRITE})[PALLET_SPRITE]
    for level, layers in enumerate(PALLET_LEVELS):
        tiles[PALLET_STACK + level] = paint_pallet_stack(icons, layers)
    for state in GLUE_STATES:
        for lot in range(len(cloth_art.LOTS)):
            tiles[glue_index(lot, state)] = draw_glue(lot, state)
    return tiles


def lua_tiles():
    return {
        "SHEETS": [{"prefix": tileset + "_", "tiles": COLUMNS * rows} for tileset, rows in zip(TILESETS, SHEET_ROWS)],
        "FIRST_SHEET_SIZE": FIRST_SHEET_SIZE,
        "FACE_COUNT": len(FACES),
        # This mod's own workstations: none since its racks moved to TP Core (0.1.85).
        "STATIONS": [],
        # What shows in TP Core's Salting Tub being packed with fish (face S's tile), and with meat.
        "TUB_FILLED": TUB_FILLED,
        # The filled overlay when the tub holds meat: each meat's first tile (face S), as TUB_FILLED is for fish.
        "TUB_MEAT": {meat: tub_meat_index(meat, 0) for meat in TUB_MEATS},
        # Every rack of TP Core's (by its name): this mod's first hanging tile and the rack's spots (SPOT_TILES tiles a
        # spot and face).
        "HANGERS": {
            "frame": {"spotSprite": FRAME_HANG, "stacks": len(SLOTS)},
            "medium": {"spotSprite": MEDIUM_HANG, "stacks": MEDIUM_HOOKS},
            "large": {"spotSprite": LARGE_HANG, "stacks": LARGE_HOOKS},
        },
        "PALLET": tile_name(PALLET),
        "PALLET_STACKS": [tile_name(PALLET_STACK + level) for level in range(len(PALLET_LEVELS))],
        # A spot's tiles: look x DRYING_STAGES + stage, then ROTTEN_TILE + a ROTTEN_LOOKS kind.
        "DRYING_STAGES": len(RACK_STAGES),
        "LOOKS": {name: look for look, name in enumerate(RACK_LOOKS)},
        "SPOT_TILES": SPOT_TILES,
        "ROTTEN_TILE": ROTTEN_TILE,
        # A piece's style (kept in its record), each drawn as one of the LOOKS.
        "STYLES": dict({name: style for style, name in enumerate(STYLE_NAMES)}, MEAT=MEAT_STYLE),
        "ROTTEN_LOOKS": {name: look for look, name in enumerate(ROTTEN_LOOKS)},
        # Bone glue's lots on TP Core's Drying Cloth: FIRST_GLUE + state x 5 + the cloth's spot.
        "FIRST_GLUE": FIRST_GLUE,
        "GLUE_STATES": {name: index for index, name in enumerate(GLUE_STATES)},
    }


def main():
    game = Path(sys.argv[1]) if len(sys.argv) > 1 else GAME
    media = Path(__file__).resolve().parent.parent / "42" / "media"
    pzart.write_lua_tiles(media, "TraditionalPreservationFishMeat", lua_tiles(), "tools/build_tileset.py")
    (media / "texturepacks").mkdir(parents=True, exist_ok=True)
    (media / "textures").mkdir(parents=True, exist_ok=True)

    tiles = build_tiles(game)
    pzart.write_pack(media / "texturepacks" / f"{NAME}.pack", tiles, NAME, tile_name, PAGE_SIZE)
    pzart.write_tiles(media / f"{NAME}.tiles", [(tileset, COLUMNS, rows) for tileset, rows in zip(TILESETS, SHEET_ROWS)], TILE_PROPS)
    write_textures(media / "textures", game)
    write_fish_models(media, game)
    for kind in ("GlueJelly", "GlueCake", "SoftenedGlue"):
        glue_icon(kind).save(media / "textures" / f"Item_{kind}.png")
    # The glue lies on TP Core's Drying Cloth: its rug depth, so a character standing there is drawn over it too.
    pzart.write_depth_assignments(media.parent.parent / "common" / "media" / "tileDepthTextureAssignments.txt",
                                  {tile_name(glue_index(lot, state)): pzart.RUG_DEPTH
                                   for state in GLUE_STATES for lot in range(len(cloth_art.LOTS))})

    # The racks' build icons, TP Core's: each rack (its tile, painted by Core's rack_tiles) with dry salt fish on it.
    core_textures = CORE / "42" / "media" / "textures"
    frame = paint_frame(FACES[0])
    dry_salt = len(RACK_STAGES) - 1  # look 0 (salt fish), dry
    for slot in range(len(SLOTS)):
        frame.alpha_composite(tiles[spot_index(0, slot, dry_salt, FRAME_HANG, len(SLOTS))])
    pzart.write_build_icon(frame, core_textures / "Item_DryingFrame.png")
    for name, paint, first, hooks in (("Medium", paint_medium_beam, MEDIUM_HANG, MEDIUM_HOOKS), ("Large", paint_large_beam, LARGE_HANG, LARGE_HOOKS)):
        icon = paint(FACES[0])
        for slot in range(hooks):
            icon.alpha_composite(tiles[spot_index(0, slot, dry_salt, first, hooks)])
        pzart.write_build_icon(icon, core_textures / f"Item_DryingBeam{name}.png")
    pallet = tiles[PALLET].copy()
    pallet.alpha_composite(tiles[PALLET_STACK + len(PALLET_LEVELS) - 1])
    pzart.write_build_icon(pallet, media / "textures" / "Item_StockfishPallet.png")
    pzart.write_container_icon(pallet, media / "textures" / "Container_StockfishPallet.png")
    # The mod list shows the large beam, which is `icon` in mod.info.
    # Its posts run off the bottom, so the fish stay big enough to read.
    pzart.write_mod_icon(icon, media.parent / "icon.png", keep=MOD_ICON_KEEP)
    print(f"wrote {NAME}.pack and {NAME}.tiles to {media}")


if __name__ == "__main__":
    main()
