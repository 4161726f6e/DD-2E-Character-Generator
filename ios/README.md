# Party Roller (iPhone app)

A SwiftUI app that rolls AD&D 2nd Edition parties with the Swift rules engine in
this repository. It runs offline, with no account. "Party Roller" is a working name.

## Open and run

1. Open `ios/PartyRoller.xcodeproj` in Xcode 16 or later. Xcode reads the Swift
   package at the repository root (`..`) for the `RulesEngine` and `RollerKit` libraries.
2. Pick an iPhone simulator and press Run. To run on a phone or upload to TestFlight,
   copy `Config/Signing.local.xcconfig.example` to `Config/Signing.local.xcconfig` and fill
   in your bundle ID and team ID (that file is ignored by git). Full steps for a
   TestFlight beta are in [TESTFLIGHT.md](TESTFLIGHT.md).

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
- **About screen** (`AboutScreen.swift`, info button on the roll screen): what the app
  is, the not-affiliated statement, privacy, the note that no rulebook text is included,
  the MIT licence and the version.
- **Accessibility**: VoiceOver reads the sheet in words ("33 hit points, armor class 4",
  "5 feet 7 inches", "THAC0, to hit armor class 0") instead of the screen's short forms,
  spells out share codes, says when a character is saved, duplicated or deleted, and
  reads each list row as one sentence. Lock buttons have 44-point touch targets and say
  whether they're locked. Problems show an icon as well as red text. All text uses the
  system text styles, so it follows the Larger Text setting. The spoken wording lives in
  `RollerKit/Spoken.swift`, with tests.
- `PartyModel.swift` holds the state and hands the work to `RollerKit`, where the
  logic and its tests live (`swift test` runs them on any platform).

## Screenshots and the simulator check

`scripts/screenshots.sh` builds the app for the simulator, runs it on a fresh
iPhone 17 Pro (or 16 Pro) simulator with a fixed party (`-ScreenshotScreen roll|detail|roster|about`,
see `RollerKit/ScreenshotDemo.swift`), checks each screen opened without a crash, and
saves PNG and JPEG screenshots at App Store Connect's required iPhone size. It also takes
review shots at the largest accessibility text size and in dark mode. CI runs it on
every push and keeps the screenshots as a build artifact named `party-roller-screenshots`.
Screenshot mode keeps its data in memory, so it never touches a saved roster.

## App Store settings

- `Config/PartyRoller.xcconfig`: bundle ID and team (from your local signing file).
- Version 1.0, build 1 (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION` in the project).
  Each upload needs a higher build number; Xcode can raise it for you when distributing.
- `Config/Info.plist`: `ITSAppUsesNonExemptEncryption = NO`, so TestFlight doesn't ask
  about export compliance (the app has no network code).
- `PartyRoller/PrivacyInfo.xcprivacy`: no tracking, no data collected, no
  required-reason APIs. The App Store privacy label is "Data Not Collected".
- `PartyRoller/Assets.xcassets`: the app icon (a gold twenty-sided die on crimson,
  drawn for this app; swap in a designer's icon any time) and the accent colour.
- [PRIVACY.md](PRIVACY.md) is a privacy policy you can link from App Store Connect.

Not yet: rolling methods other than 3d6 in order, proficiency and spell picks (the
Swift engine doesn't roll them yet), per-spell notes, and iCloud sync (every saved
field has a default, so CloudKit can be added later). The PDF uses the standard PDF
fonts, so letters outside Western European alphabets print as "?".
