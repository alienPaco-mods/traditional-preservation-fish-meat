#!/usr/bin/env python3
"""Expected meat calories of one animal butchered as vanilla does it, and with Fish & Meat's factors (ButcheringUtil.addAnimalPart, giveMeatModified,
modifyMeat, 42.22), so Fish & Meat's butchering factors (F.BUTCHER_FACTORS) can be set against targets.

Counts: base rows x size x 2.8 on the hook (0.6 on the ground) x meatRatio, the maximum x(1 + floor(skill/2)/10),
ZombRand(min, max) from floor(min) to floor(max) - 1. Grades: Prime and Medium take baseChance (20, 50) x size x
meatRatio x skill/7 percent of the count in turn, Poor the rest; each cut's hunger and calories x size x meatRatio x
its hungerBoost (3, 2, 1; x0.6 on the ground). The 0.9-1.1 noise averages out. An animal with no hook (rabbits,
birds) counts as hooked: addAnimalPart drops fromGround when the type can't go on one, so its rows get x2.8.
Checked against the long save: two Swamp does (0.87 x 0.97, Butchering 10) gave 16 cuts and about 25,500 kcal each;
the Angus bull (0.83 x 0.90, Butchering 5) 49 cuts.

Usage: python3 tools/butcher_yield.py
"""
import sys

KCAL = {"Steak": 220, "Beef": 440, "PorkChop": 150, "Pork": 300, "MuttonChop": 234, "Venison": 440,
        "Rabbitmeat": 969, "Veal": 200, "LambChop": 280}
# Animal: rows (cut, min, max), typical size, the breed's average meat gene, on the hook?, Fish & Meat's factors
# (COUNT on the rows, CALORIES on each cut: TraditionalPreservationFishMeatButcher.lua), Butchering skill.
ANIMALS = {
    "Angus": ([("Steak", 10, 18), ("Beef", 10, 18)], 0.9, 0.85, True, (1.5, 5.4)),
    "Simmental": ([("Steak", 10, 18), ("Beef", 10, 18)], 0.9, 0.65, True, (1.85, 6.33)),
    "Holstein": ([("Steak", 10, 18), ("Beef", 10, 18)], 0.9, 0.45, True, (2.4, 11.05)),
    "calf (gene 0.65)": ([("Veal", 10, 18)], 1.0, 0.65, True, (1.25, 7.5)),
    "pig": ([("PorkChop", 8, 13), ("Pork", 8, 13)], 0.9, 0.65, True, (1.5, 6.4)),
    "piglet": ([("PorkChop", 3, 7), ("Pork", 3, 7)], 1.0, 0.65, True, (1, 1)),
    "Suffolk sheep": ([("MuttonChop", 9, 15)], 1.0, 0.85, True, (1.25, 2.3)),
    "Rambouillet sheep": ([("MuttonChop", 9, 15)], 1.0, 0.45, True, (2.2, 5.01)),
    "Friesian sheep": ([("MuttonChop", 9, 15)], 1.0, 0.45, True, (2.2, 4.42)),
    "Rambouillet lamb": ([("LambChop", 4, 9)], 1.0, 0.45, True, (2.2, 5.87)),
    "Suffolk lamb": ([("LambChop", 4, 9)], 1.0, 0.85, True, (1.25, 2.7)),
    "deer": ([("Venison", 10, 19)], 0.9, 0.9, True, (1, 1.4)),
    "rabbit": ([("Rabbitmeat", 4, 7)], 1.0, 0.95, True, (1, 150 / 969)),
    "save: rabbit doe": ([("Rabbitmeat", 4, 7)], 0.87, 0.97, True, (1, 1), 10),
    "save: bull, sk 5": ([("Steak", 10, 18), ("Beef", 10, 18)], 0.83, 0.90, True, (1, 1), 5),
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
    print(f"{'':18} {'vanilla':>20}   {'Fish & Meat':>20}")
    for name, (rows, size, ratio, hook, (count, kcal), *skill) in ANIMALS.items():
        cuts, total = expected(rows, size, ratio, hook, *skill)
        more = [(cut, lo * count, hi * count) for cut, lo, hi in rows]
        fm_cuts, fm_total = expected(more, size, ratio, hook, *skill)
        print(f"{name:18} {cuts:4.0f} cuts {total:9,.0f} kcal   {fm_cuts:4.0f} cuts {fm_total * kcal:9,.0f} kcal")
    # The roof (F.BUTCHER_TYPICAL): an animal above the typical size x gene.
    for name, rows, size, gene, typical, count, kcal in (
            ("Angus 1.1 x 0.95", [("Steak", 10, 18), ("Beef", 10, 18)], 1.1, 0.95, 0.765, 1.5, 5.4),
            ("pig 0.9 x 0.99", [("PorkChop", 8, 13), ("Pork", 8, 13)], 0.9, 0.99, 0.585, 1.5, 6.4)):
        more = [(cut, lo * count, hi * count) for cut, lo, hi in rows]
        share = min(1, (typical / (size * gene)) ** 2)
        print(f"{name:18} roof: {expected(more, size, gene, True)[1] * kcal * share:9,.0f} kcal (without it "
              f"{expected(more, size, gene, True)[1] * kcal:9,.0f})")


if __name__ == "__main__":
    main()
