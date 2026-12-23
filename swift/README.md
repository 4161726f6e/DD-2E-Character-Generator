# Swift rules engine

`RulesEngine` is a Swift package that rolls AD&D 2E characters from the same
`rules/*.json` files as `rules_engine.py`. It is the core of the planned iPhone app:
pure functions, no UI, no network.

Given the same seed and request, the Swift and Python engines produce the same
character, field for field. The tests prove it on the 97 characters in
`tests/corpus/characters.json`, and `swift/cross_check.py` compares about 10,600 more.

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
(`--rules rules --seed 1000 --count 5 --level 9 --race Elf --class Fighter/Mage`).

`.github/workflows/swift.yml` runs the tests and the cross-check on Linux, and the
tests plus an iOS build on macOS.

## Keeping the engines in step

The order in which the engine rolls dice is part of the format. A change that
alters characters goes into `rules_engine.py` and `RulesEngine.swift` together,
followed by `python3 tests/make_corpus.py` and a review of the corpus diff. Both test
suites then have to pass.

Not ported yet, because the Python engine still picks them with Python's own random
module: weapon and nonweapon proficiency picks, spell picks and followers.
