#!/usr/bin/env python3
"""Expected meat calories of one animal butchered as vanilla does it (ButcheringUtil.addAnimalPart, giveMeatModified,
modifyMeat, 42.22), so Fish & Meat's butchering factors (F.BUTCHER_FACTORS) can be set against targets.

Counts: base rows x size x 2.8 on the hook (0.6 on the ground) x meatRatio, the maximum x(1 + floor(skill/2)/10),
ZombRand(min, max) from floor(min) to floor(max) - 1. Grades: Prime and Medium take baseChance (20, 50) x size x
meatRatio x skill/7 percent of the count in turn, Poor the rest; each cut's hunger and calories x size x meatRatio x
its hungerBoost (3, 2, 1; x0.6 on the ground). The 0.9-1.1 noise averages out. An animal with no hook (rabbits,
birds) counts as hooked: addAnimalPart drops fromGround when the type can't go on one, so its rows get x2.8.
Checked against the long save: two Swamp does (0.87 x 0.97, Butchering 10) gave 16 cuts and about 25,500 kcal each;
the Angus bull (0.83 x 0.90, Butchering 5) 49 cuts.

Usage: python3 tools/butcher_yield.py [factor overrides as species=factor]
"""
import sys

KCAL = {"Steak": 220, "Beef": 440, "PorkChop": 150, "Pork": 300, "MuttonChop": 234, "Venison": 440,
        "Rabbitmeat": 969, "Veal": 200, "LambChop": 280}
# Animal: rows (cut, min, max), typical size, typical meatRatio, on the hook?
ANIMALS = {
    "bull (Angus)": ([("Steak", 10, 18), ("Beef", 10, 18)], 0.9, 0.85, True, "cattle"),
    "cow (Holstein)": ([("Steak", 10, 18), ("Beef", 10, 18)], 0.9, 0.6, True, "cattle"),
    "calf": ([("Veal", 10, 18)], 1.0, 0.85, True, "calf"),
    "pig": ([("PorkChop", 8, 13), ("Pork", 8, 13)], 0.9, 0.85, True, "pig"),
    "piglet": ([("PorkChop", 3, 7), ("Pork", 3, 7)], 1.0, 0.85, True, "piglet"),
    "sheep": ([("MuttonChop", 9, 15)], 1.0, 0.85, True, "sheep"),
    "lamb": ([("LambChop", 4, 9)], 1.0, 0.85, True, "lamb"),
    "deer": ([("Venison", 10, 19)], 0.9, 0.9, True, "deer"),
    "rabbit": ([("Rabbitmeat", 4, 7)], 1.0, 0.95, True, "rabbit"),
    "save: rabbit doe": ([("Rabbitmeat", 4, 7)], 0.87, 0.97, True, "rabbit"),
    "save: bull, sk 5": ([("Steak", 10, 18), ("Beef", 10, 18)], 0.83, 0.90, True, "cattle", 5),
}
GRADED = {"Steak", "Beef", "PorkChop", "Pork", "MuttonChop", "Venison", "Rabbitmeat", "Veal", "LambChop"}


def expected(rows, size, ratio, hook, skill=10, kcal=KCAL):
    mult = 2.8 if hook else 0.6
    skill_index = 1 + (skill // 2) / 10
    total, cuts = 0.0, 0.0
    for cut, lo, hi in rows:
        mn, mx = lo * size * mult * ratio, hi * size * mult * skill_index * ratio
        a, b = int(mn), int(mx) - 1
        nb = max(1, (a + b) / 2) if b >= a else max(1, a)
        cuts += nb
        if cut not in GRADED:
            total += nb * kcal[cut] * size * ratio
            continue
        left, boosts = nb, 0.0
        for chance, boost in ((20, 3), (50, 2)):
            given = round(left * min(100, chance * size * ratio * skill / 7) / 100)
            boosts += given * boost * (0.6 if not hook else 1)
            left -= given
        boosts += left * 1 * (0.6 if not hook else 1)
        total += boosts * kcal[cut] * size * ratio
    return cuts, total


def main():
    factors = {"cattle": 1, "calf": 1, "pig": 1, "piglet": 1, "sheep": 1, "lamb": 1, "deer": 1, "rabbit": 1}
    for arg in sys.argv[1:]:
        k, v = arg.split("=")
        factors[k] = float(v)
    for name, (rows, size, ratio, hook, kind, *skill) in ANIMALS.items():
        cuts, kcal = expected(rows, size, ratio, hook, *skill)
        print(f"{name:16} {cuts:5.0f} cuts  {kcal:9,.0f} kcal  x{factors[kind]:<4} -> {kcal * factors[kind]:9,.0f}")


if __name__ == "__main__":
    main()
