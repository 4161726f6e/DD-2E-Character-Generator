import Foundation
import RulesEngine

/// How a saved character is kept: its share code (the request that rebuilds it), the
/// fields the player had locked, and their notes. The app stores these in SwiftData;
/// everything that turns them back into a character lives here, so it is tested on
/// any platform.
public struct SavedCharacterState: Sendable, Hashable, Codable {
    public var code: String
    public var lockKeys: [String]
    public var notes: String
    /// Kept so the roster list shows without rebuilding every character.
    public var name: String
    public var summary: String

    public init(code: String, lockKeys: [String] = [], notes: String = "", name: String, summary: String) {
        self.code = code
        self.lockKeys = lockKeys
        self.notes = notes
        self.name = name
        self.summary = summary
    }
}

extension LockableField {
    /// A stable name for saving the lock: "race", "class", "gender", "name" or "STR" to "CHA".
    public var storageKey: String {
        switch self {
        case .race: return "race"
        case .className: return "class"
        case .gender: return "gender"
        case .name: return "name"
        case .ability(let a): return a.rawValue
        }
    }

    public init?(storageKey: String) {
        switch storageKey {
        case "race": self = .race
        case "class": self = .className
        case "gender": self = .gender
        case "name": self = .name
        default:
            guard let a = Ability(rawValue: storageKey) else { return nil }
            self = .ability(a)
        }
    }
}

extension PartyMember {
    /// The locks in a fixed order, ready to save.
    public var lockKeys: [String] {
        let order = ["race", "class", "gender", "name"] + Ability.allCases.map(\.rawValue)
        let keys = Set(locks.map(\.storageKey))
        return order.filter(keys.contains)
    }
}

/// A character rebuilt from a share code.
public struct RebuiltCharacter: Sendable, Hashable {
    public var member: PartyMember
    /// False when the code was made with other rules: the character may differ from
    /// the one that was shared.
    public var rulesMatch: Bool

    public static let otherRulesNote =
        "This code was made with a different version of the rules, so this character may not match the one that was shared."
}

extension PartyRoller {
    /// The share code for a character: the request it was rolled from.
    public func shareCode(_ member: PartyMember) throws -> String {
        try ShareCode.encode(member.request, rules: engine.rules)
    }

    /// Rebuilds a character from a share code (or text holding one), with the given locks set.
    public func rebuild(code: String, lockKeys: [String] = [], id: UUID = UUID()) throws -> RebuiltCharacter {
        let decoded = try ShareCode.decode(code, rules: engine.rules)
        let character = try engine.generateCharacter(decoded.request)
        var member = PartyMember(id: id, request: decoded.request, character: character)
        for field in lockKeys.compactMap(LockableField.init(storageKey:)) where !member.isLocked(field) {
            member.toggleLock(field)
        }
        return RebuiltCharacter(member: member, rulesMatch: decoded.rulesMatch)
    }

    /// What to save for a character.
    public func savedState(_ member: PartyMember, notes: String = "") throws -> SavedCharacterState {
        SavedCharacterState(code: try shareCode(member), lockKeys: member.lockKeys, notes: notes,
                            name: member.character.name, summary: member.summary)
    }
}

/// The words that go with a shared code, for a message or a post.
public enum ShareText {
    public static func message(_ member: PartyMember, code: String, appName: String = "Party Roller") -> String {
        let c = member.character
        let levels = c.classLevels.map { String($0.level) }.joined(separator: "/")
        return "\(c.name), \(c.gender) \(c.race) \(c.className) \(levels). Share code \(code). "
            + "Enter it in \(appName) to roll the same character."
    }
}

/// Sorting and searching the saved roster.
public enum RosterSearch {
    /// Whether a saved character matches what was typed in the search box: every word
    /// must appear in the name, the summary or the notes, ignoring case and accents.
    public static func matches(_ state: SavedCharacterState, query: String) -> Bool {
        let words = query.split(separator: " ").map(String.init)
        if words.isEmpty { return true }
        let haystack = [state.name, state.summary, state.notes].joined(separator: " ")
        return words.allSatisfy { haystack.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }
}
