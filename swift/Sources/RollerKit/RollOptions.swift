import RulesEngine

/// The roll screen's settings: how many characters, at what level, and an optional
/// race and class for the whole party. Nil means "any".
public struct RollOptions: Sendable, Hashable {
    public static let partySizes = 1...8
    public static let levels = 1...20

    public var count: Int
    public var level: Int
    public private(set) var race: String?
    public private(set) var className: String?

    public init(count: Int = 4, level: Int = 1) {
        self.count = min(max(count, Self.partySizes.lowerBound), Self.partySizes.upperBound)
        self.level = min(max(level, Self.levels.lowerBound), Self.levels.upperBound)
    }

    /// Sets the race. A class the new race can't take is cleared, so the pickers
    /// never hold a pair the engine would refuse.
    public mutating func setRace(_ race: String?, rules: RulesData) {
        self.race = race
        if let c = className, !RollChoices.classes(rules, race: race).contains(c) { className = nil }
    }

    /// Sets the class. Pass only a value from `RollChoices.classes(rules, race:)`.
    public mutating func setClass(_ className: String?) { self.className = className }
}

/// What the pickers offer, in the order the rules files list them.
public enum RollChoices {
    public static func races(_ rules: RulesData) -> [String] { rules.races.order }

    /// The classes the race can take; with no race, every class some race can take.
    public static func classes(_ rules: RulesData, race: String?) -> [String] {
        if let race { return rules.races.races[race]?.classes ?? [] }
        var seen = Set<String>(), out: [String] = []
        for r in rules.races.order {
            for c in rules.races.races[r]?.classes ?? [] where seen.insert(c).inserted { out.append(c) }
        }
        return out
    }
}
