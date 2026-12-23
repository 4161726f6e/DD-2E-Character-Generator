import Foundation
import Testing
@testable import RulesEngine

/// Field locks. The same cases run in Python in tests/test_locks.py, and
/// swift/cross_check.py compares both engines on locked characters.
@Suite struct LockTests {
    let engine = Fixtures.engine

    @Test func noLocksChangesNothing() throws {
        for seed in UInt64(0)..<50 {
            let plain = try engine.generateCharacter(CharacterRequest(seed: seed, level: 5))
            let empty = try engine.generateCharacter(CharacterRequest(seed: seed, level: 5, locks: CharacterLocks()))
            #expect(plain == empty)
        }
    }

    @Test func lockedScoresAreKeptAsRolled() throws {
        let locks = CharacterLocks(abilities: [.STR: 17, .CHA: 6])
        for seed in UInt64(0)..<200 {
            let c = try engine.generateCharacter(CharacterRequest(seed: seed, level: 3, locks: locks))
            #expect(c.rolledAbilities.STR == 17 && c.rolledAbilities.CHA == 6)
        }
    }

    @Test func genderAndNameLocks() throws {
        let locks = CharacterLocks(gender: "Female", name: "  Ada ")
        for seed in UInt64(0)..<100 {
            let c = try engine.generateCharacter(CharacterRequest(seed: seed, locks: locks))
            #expect(c.gender == "Female" && c.name == "Ada")
        }
    }

    @Test func locksAreRecordedInTheRequest() throws {
        let c = try engine.generateCharacter(CharacterRequest(seed: 7, level: 2,
                                                              locks: CharacterLocks(abilities: [.WIS: 15], name: "Ada")))
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(c)) as! [String: Any]
        let request = json["request"] as! [String: Any]
        #expect(request["level"] as? Int == 2)
        let locks = request["locks"] as! [String: Any]
        #expect((locks["abilities"] as? [String: Int]) == ["WIS": 15])
        #expect(locks["name"] as? String == "Ada")
        #expect(locks["gender"] == nil)
    }

    @Test(arguments: [
        (CharacterLocks(abilities: [.STR: 19]), "Locked STR must be 3 to 18."),
        (CharacterLocks(abilities: [.DEX: 2]), "Locked DEX must be 3 to 18."),
        (CharacterLocks(abilities: Dictionary(uniqueKeysWithValues: Ability.allCases.map { ($0, 3) })),
         "Locked scores are too low to reach the minimum average."),
        (CharacterLocks(gender: "Other"), "Locked gender must be Male or Female."),
        (CharacterLocks(name: "  "), "Locked name can't be empty."),
    ])
    func badLocksAreRefused(locks: CharacterLocks, message: String) {
        #expect(throws: RulesError.invalidRequest(message)) {
            try engine.generateCharacter(CharacterRequest(seed: 1, locks: locks))
        }
    }
}
