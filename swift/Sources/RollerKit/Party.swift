import Foundation
import RulesEngine

/// A part of a character that can be kept while the rest is re-rolled.
public enum LockableField: Hashable, Sendable {
    case race, className, gender, name
    case ability(Ability)
}

/// One character in the rolled party, with the locks the player has set on it.
public struct PartyMember: Identifiable, Sendable, Hashable {
    /// Stays the same when the character is re-rolled, so a screen showing it can follow along.
    public let id: UUID
    public private(set) var request: CharacterRequest
    public private(set) var character: Character
    public private(set) var locks: Set<LockableField>

    init(id: UUID = UUID(), request: CharacterRequest, character: Character, locks: Set<LockableField> = []) {
        self.id = id
        self.request = request
        self.character = character
        self.locks = locks
    }

    public func isLocked(_ field: LockableField) -> Bool { locks.contains(field) }

    /// Locks or unlocks a field. A name belongs to a gender's list, so locking the
    /// name locks the gender too, and unlocking the gender unlocks the name.
    public mutating func toggleLock(_ field: LockableField) {
        if locks.contains(field) {
            locks.remove(field)
            if field == .gender { locks.remove(.name) }
        } else {
            locks.insert(field)
            if field == .name { locks.insert(.gender) }
        }
    }

    /// The request a re-roll uses: a new seed, the party's level, race and class
    /// (or this character's where they are locked), and the field locks.
    public func rerollRequest(seed: UInt64) -> CharacterRequest {
        var engineLocks = CharacterLocks()
        for case .ability(let a) in locks { engineLocks.abilities[a] = character.rolledAbilities[a] }
        if locks.contains(.gender) { engineLocks.gender = character.gender }
        if locks.contains(.name) { engineLocks.name = character.name }
        return CharacterRequest(seed: seed, level: request.level,
                                race: locks.contains(.race) ? character.race : request.race,
                                className: locks.contains(.className) ? character.className : request.className,
                                locks: engineLocks)
    }

    /// A one-line summary for the party list, such as "Elf Fighter/Mage 9/10 · HP 33 · AC 4".
    public var summary: String {
        let levels = character.classLevels.map { String($0.level) }.joined(separator: "/")
        return "\(character.race) \(character.className) \(levels) · HP \(character.hitPoints) · AC \(character.armorClass)"
    }
}

/// Rolls parties and re-rolls single characters. Pure apart from the seeds it draws,
/// so the screens stay thin and the logic is tested on any platform.
public struct PartyRoller: Sendable {
    public let engine: RulesEngine

    public init(engine: RulesEngine) { self.engine = engine }

    public init(rules: RulesData) { self.engine = RulesEngine(rules: rules) }

    /// Rolls `options.count` characters, each from its own random seed.
    public func rollParty<G: RandomNumberGenerator>(_ options: RollOptions, using rng: inout G) throws -> [PartyMember] {
        try (0..<options.count).map { _ in
            let request = CharacterRequest(seed: rng.next(), level: options.level, race: options.race,
                                           className: options.className)
            return PartyMember(request: request, character: try engine.generateCharacter(request))
        }
    }

    public func rollParty(_ options: RollOptions) throws -> [PartyMember] {
        var rng = SystemRandomNumberGenerator()
        return try rollParty(options, using: &rng)
    }

    /// Re-rolls one character, keeping its locked fields and its place in the party.
    public func reroll<G: RandomNumberGenerator>(_ member: PartyMember, using rng: inout G) throws -> PartyMember {
        let request = member.rerollRequest(seed: rng.next())
        if let problem = lockProblem(request) { throw RulesError.invalidRequest(problem) }
        return PartyMember(id: member.id, request: request, character: try engine.generateCharacter(request),
                           locks: member.locks)
    }

    public func reroll(_ member: PartyMember) throws -> PartyMember {
        var rng = SystemRandomNumberGenerator()
        return try reroll(member, using: &rng)
    }

    /// A quick check for locked scores that the requested race and class can never
    /// accept, so the app can say why at once instead of trying for seconds. Nil when
    /// the request looks possible (the engine still has the last word).
    public func lockProblem(_ request: CharacterRequest) -> String? {
        let locked = request.locks.abilities
        guard !locked.isEmpty else { return nil }
        let rules = engine.rules
        let races = request.race.map { [$0] } ?? rules.races.order
        for raceName in races {
            guard let race = rules.races.races[raceName] else { continue }
            let fits = locked.allSatisfy { a, v in
                race.minimums[a.rawValue].map { v >= $0 } ?? true && race.maximums[a.rawValue].map { v <= $0 } ?? true
            }
            guard fits else { continue }
            guard let className = request.className else { return nil }
            guard race.classes.contains(className), let parts = rules.combinations[className]?.classes else { continue }
            let meets = locked.allSatisfy { a, v in
                let adjusted = min(v + (race.adjustments[a.rawValue] ?? 0), 18)
                return parts.allSatisfy { (rules.classes[$0]?.requirements[a.rawValue] ?? 0) <= adjusted }
            }
            if meets { return nil }
        }
        let scores = Ability.allCases.compactMap { a in locked[a].map { "\(a.rawValue) \($0)" } }.joined(separator: ", ")
        let who = [request.race, request.className].compactMap { $0 }.joined(separator: " ")
        return who.isEmpty ? "No race can start with \(scores)." : "A \(who) can't have \(scores)."
    }

    /// Rebuilds a character from its request, as a shared code will in week 5.
    public func rebuild(_ request: CharacterRequest) throws -> Character {
        try engine.generateCharacter(request)
    }
}
