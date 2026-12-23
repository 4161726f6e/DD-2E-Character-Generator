import Foundation
import RulesEngine

/// A fixed party and roster for App Store screenshots and the simulator check in CI.
/// The app turns this on only when launched with `-ScreenshotScreen <screen>`, keeps
/// its data in memory for that run, and never touches the player's saved roster.
public enum ScreenshotDemo {
    public enum Screen: String, CaseIterable, Sendable {
        case roll, detail, roster, about
    }

    public static let argument = "-ScreenshotScreen"

    /// The screen named after `-ScreenshotScreen` in the launch arguments, if any.
    public static func screen(arguments: [String]) -> Screen? {
        guard let i = arguments.firstIndex(of: argument), i + 1 < arguments.count else { return nil }
        return Screen(rawValue: arguments[i + 1].lowercased())
    }

    /// Five characters at level 7: enough to fill the roll screen with a mix of races
    /// and classes, including a multiclass character and spellcasters.
    public static let options = RollOptions(count: 5, level: 7)
    public static let seed: UInt64 = 2033

    public static func party(_ roller: PartyRoller) throws -> [PartyMember] {
        var rng = SplitMix64(state: seed)
        return try roller.rollParty(options, using: &rng)
    }

    /// The same party as saved characters, with notes, for the roster screenshot.
    public static func roster(_ roller: PartyRoller) throws -> [SavedCharacterState] {
        let party = try party(roller)
        return try party.enumerated().map { i, member in
            try roller.savedState(member, notes: notes[i % notes.count])
        }
    }

    static let notes = [
        "Joined the party at the Brass Lantern. Owes Mira 40 gp.",
        "Carries the only map of the Greywater caves.",
        "",
        "Sworn to find her missing brother.",
        "Keeps the party's treasure ledger.",
    ]

    /// A small fixed random source, so every run shows the same characters.
    struct SplitMix64: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }
}
