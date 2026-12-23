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

## What's in it

- **Roll screen** (`RollScreen.swift`): 1 to 8 characters, level 1 to 20, and an
  optional race and class. The class list follows the race. Swipe a character to
  re-roll it.
- **Character detail screen** (`CharacterDetailScreen.swift`): identity, levels and
  experience, abilities with their modifiers, hit points, armour class, THAC0, saving
  throws, class features (thief skills, spell slots, school, spheres, mythos) and
  proficiency slots. Name, gender, race, class and each score have a lock; Re-roll
  keeps what's locked and rolls the rest.
- **Roster** (`RosterScreen.swift`, `SavedCharacterScreen.swift`, `SavedCharacter.swift`):
  save a rolled character from its screen's share menu or by swiping right on the
  party list. Saved characters live on the phone in SwiftData, with notes, search,
  duplicate and delete. A saved character keeps its locks and can be re-rolled; the
  saved copy then changes to the new roll. Each one is stored as its share code, so
  what is saved is exactly what a friend gets.
- **Share codes** (share menu, `EnterCodeScreen.swift`): send a character's code as a
  message or copy it; on another phone, Roster > Enter share code takes the code or
  the whole message and rebuilds the identical character. The Python script prints
  and reads the same codes (`-k`).
- **PDF character sheet** (share menu, `SheetPDFFile.swift`): a two-column sheet with
  the share code at the top and the notes (or lines to write on) at the end, on
  Letter paper in the US and the other regions that use it, A4 elsewhere. The file is
  made only when the player picks where to send it.
- `PartyModel.swift` holds the state and hands the work to `RollerKit`, where the
  logic and its tests live (`swift test` runs them on any platform).

Not yet: rolling methods other than 3d6 in order, proficiency and spell picks (the
Swift engine doesn't roll them yet), per-spell notes, and iCloud sync (every saved
field has a default, so CloudKit can be added later). The PDF uses the standard PDF
fonts, so letters outside Western European alphabets print as "?".
