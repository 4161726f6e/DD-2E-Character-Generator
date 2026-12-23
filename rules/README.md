# Rules data

These JSON files hold every table the generator uses. The Python script reads them
through `rules_engine.py`, and an iOS (Swift) app can bundle the same files, so the
two never disagree about a number.

| File | What it holds |
|---|---|
| `abilities.json` | Ability score tables (PHB Tables 1-6), keyed by score; exceptional strength as `18/01-50` and so on |
| `races.json` | Minimum and maximum scores, adjustments, allowed classes, alignments, height, weight and age dice, special abilities, thief skill and saving throw bonuses |
| `classes.json` | Each class's group, ability requirements, alignments, experience table and racial level limits; `combinations` lists the class choices the generator offers, with armour and weapon lists |
| `class_groups.json` | Warrior, priest, rogue and wizard hit dice, name level, THAC0, saving throws and proficiency slots |
| `class_features.json` | Attacks per round, fighter specialist attacks, ranger stealth, thief and bard skills, backstab |
| `spells.json` | Spell slots by level, wizard schools, priest spheres and mythoi (spell names and game statistics stay in the CSV files) |
| `equipment.json` | Armour base AC and weapon lists |
| `nonweapon_proficiencies.json` | Nonweapon proficiency groups |

Arrays by level are indexed by `level - 1` and cover levels 1 to 20.

## Rules the engine applies

- **Hit points:** one die per level up to name level (warriors and priests 9, rogues and wizards 10), then a fixed bonus per level (warrior +3, priest +2, rogue +2, wizard +1). Constitution adjusts each die, never below 1, and stops after name level. Only warriors get more than +2.
- **Multiclass:** experience is split evenly. Each class gets the experience the fastest class needs for the requested level (ignoring classes the race caps below it), so no class goes above the request. Hit points are the classes' totals added and divided by the number of classes, dropping fractions. THAC0 and each saving throw use the best class. Proficiency slots use the best starting slots and the best progression.
- **Level limits:** a class stops at its racial limit (DMG Table 7). Humans and races without a listed limit are uncapped.

## Seeded dice

Characters are rolled with SplitMix64 so any language can reproduce them from a seed:

```
next():   state = (state + 0x9E3779B97F4A7C15) mod 2^64
          z = state
          z = ((z xor (z >> 30)) * 0xBF58476D1CE4E5B9) mod 2^64
          z = ((z xor (z >> 27)) * 0x94D049BB133111EB) mod 2^64
          return z xor (z >> 31)
randint(a, b):  n = b - a + 1; limit = 2^64 - (2^64 mod n)
                repeat x = next() until x < limit; return a + (x mod n)
choice(list):   list[randint(0, len(list) - 1)]
```

The order in which `generate_character` rolls is part of the format. The corpus in
`tests/corpus/characters.json` pins it: a new engine is correct when it reproduces
every character there.
