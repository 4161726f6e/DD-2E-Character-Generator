# Party Roller (iPhone app)

A SwiftUI app that rolls AD&D 2nd Edition parties with the Swift rules engine in
this repository. It runs offline, with no account. "Party Roller" is a working name.

## Open and run

1. Open `ios/PartyRoller.xcodeproj` in Xcode 16 or later. Xcode reads the Swift
   package at the repository root (`..`) for the `RulesEngine` and `RollerKit` libraries.
2. Pick an iPhone simulator and press Run. To run on a phone, choose your team under
   Signing & Capabilities and change the bundle identifier from `com.example.partyroller`.

The build copies `rules/` and the two name lists from the repository root into the
app, so Python and the app always read the same tables.

## What's in it (week 4 of the plan)

- **Roll screen** (`RollScreen.swift`): 1 to 8 characters, level 1 to 20, and an
  optional race and class. The class list follows the race. Swipe a character to
  re-roll it.
- **Character detail screen** (`CharacterDetailScreen.swift`): identity, levels and
  experience, abilities with their modifiers, hit points, armour class, THAC0, saving
  throws, class features (thief skills, spell slots, school, spheres, mythos) and
  proficiency slots. Name, gender, race, class and each score have a lock; Re-roll
  keeps what's locked and rolls the rest.
- `PartyModel.swift` holds the state and hands the work to `RollerKit`, where the
  logic and its tests live (`swift test` runs them on any platform).

Not yet: rolling methods other than 3d6 in order, proficiency and spell picks (the
Swift engine doesn't roll them yet), saving, PDF export and share codes (week 5).
