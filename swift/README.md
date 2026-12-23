# Swift rules engine

`RulesEngine` is a Swift package that rolls AD&D 2E characters from the same
`rules/*.json` files as `rules_engine.py`. It is the core of the planned iPhone app:
pure functions, no UI, no network.

Given the same seed and request, the Swift and Python engines produce the same
character, field for field. The tests prove it on the 97 characters in
`tests/corpus/characters.json`, and `swift/cross_check.py` compares about 11,400 more,
800 of them with field locks.

## Use it

Add this repository as a Swift package dependency (`Package.swift` is at the
repository root) and depend on the `RulesEngine` product.

```swift
import RulesEngine

let rules = try RulesData(rulesDirectory: rulesFolderURL)   // rules/ plus the two name lists
let engine = RulesEngine(rules: rules)
let hero = try engine.generateCharacter(CharacterRequest(seed: 4242, level: 10, race: "Elf", className: "Fighter/Mage"))
print(hero.name, hero.hitPoints, hero.classLevels.map(\.level))   // [9, 10]
```

`RulesData(rulesDirectory:)` reads the eight JSON files from that folder and the name
lists (`male_names.txt`, `female_names.txt`) from the folder above it; pass
`namesDirectory:` to read them from somewhere else. An app copies `rules/` and the
two name lists into its bundle, or reads them its own way and calls
`RulesData(files:names:)`. Loading from a folder also means house-rule tables can be
swapped in without a new build.

A `Character` encodes (with `JSONEncoder`) to exactly the JSON that
`rules_engine.generate_character` returns. Saving the request (seed, level, race,
class) is enough to rebuild a character later.

### Field locks

`CharacterRequest(locks:)` keeps parts of a character while the rest is rolled: any
of the six scores (as rolled, before the race's adjustment), the gender and the
name. Python takes the same thing as `generate_character(..., locks={'abilities':
{'STR': 17}, 'gender': 'Female', 'name': 'Ada'})`. Locked fields still use up their
dice, so a request without locks rolls exactly what it did before, and the locks are
recorded under `request.locks` in the character's JSON.

Errors are `RulesError.invalidRequest` (for example "Dwarf Mage is not a valid
option.", the same wording as the Python engine) or `RulesError.badData` when a rules
file is missing a value.

## Test it

```
swift test                                    # corpus, dice and rules tests
swift build -c release --product dd2e-rules
python3 swift/cross_check.py "$(swift build -c release --show-bin-path)/dd2e-rules"
```

`dd2e-rules` is a small command-line tool that prints characters as JSON lines
(`--rules rules --seed 1000 --count 5 --level 9 --race Elf --class Fighter/Mage`),
or their share codes with `--output code`; `--code-file FILE` rebuilds every code in a
file. The cross-check also has Swift write the same share codes as Python and rebuild
the same characters from Python's codes.

### Share codes

`ShareCode.encode(request, rules:)` turns a request into a short code such as
`2E-04CV-8TMJ-45GM-HB4S-M8`, and `ShareCode.decode(text, rules:)` reads it back from a
code or from a whole pasted message. The format is byte for byte the one in
`share_codes.py`, described at the top of `ShareCode.swift`: a version, a 16-bit
fingerprint of the rules files and name lists, the level, the seed, 16-bit ids for
the race, class and a listed name, the locked scores and a check byte, in Crockford
base32. A code from other rules still decodes, with `rulesMatch` false, since the
same seed may then roll a different character. `tests/corpus/share_codes.json` holds
codes both test suites check, including broken ones and the error each must give.

`.github/workflows/swift.yml` runs the tests and the cross-check on Linux, and the
tests, an iOS build and a build of the iPhone app on macOS.

## RollerKit

`RollerKit` is what the iPhone app's screens show and do, kept out of SwiftUI so it
builds and is tested on Linux: `RollOptions` and `RollChoices` (party size, level,
race and class pickers), `PartyRoller` and `PartyMember` (rolling a party, field
locks, re-rolling one character), `CharacterSheet` (every line of the detail
screen as text), `SheetPDF` (the printable sheet, laid out and written as PDF bytes
in plain Swift with the standard Helvetica fonts), and `SavedCharacterState`,
`PartyRoller.rebuild(code:)` and `ShareText` (what the roster saves and how a shared
code comes back). The app itself is in `ios/`.

## Keeping the engines in step

The order in which the engine rolls dice is part of the format. A change that
alters characters goes into `rules_engine.py` and `RulesEngine.swift` together,
followed by `python3 tests/make_corpus.py` and a review of the corpus diff. Both test
suites then have to pass.

Not ported yet, because the Python engine still picks them with Python's own random
module: weapon and nonweapon proficiency picks, spell picks and followers.
