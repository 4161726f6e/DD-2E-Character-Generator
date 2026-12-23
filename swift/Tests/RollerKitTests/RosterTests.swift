import Foundation
import Testing
import RulesEngine
@testable import RollerKit

@Suite struct RosterTests {
    let roller = Fixtures.roller

    func party() throws -> [PartyMember] {
        var o = RollOptions(count: 8, level: 9)
        o.setRace("Elf", rules: Fixtures.rules)
        var seeds = CountingSeeds(state: 3)
        return try roller.rollParty(o, using: &seeds)
    }

    @Test func savedCharacterComesBackTheSame() throws {
        for member in try party() {
            let saved = try roller.savedState(member, notes: "Owes the guild 40 gp.")
            let back = try roller.rebuild(code: saved.code, lockKeys: saved.lockKeys)
            #expect(back.rulesMatch)
            #expect(back.member.character == member.character)
            #expect(back.member.request == member.request)
            #expect(saved.name == member.character.name && saved.summary == member.summary)
        }
    }

    @Test func rerolledCharacterWithLocksComesBackWithItsLocks() throws {
        var member = try party()[0]
        member.toggleLock(.ability(.STR))
        member.toggleLock(.name)
        member.toggleLock(.race)
        var seeds = CountingSeeds(state: 99)
        let rerolled = try roller.reroll(member, using: &seeds)
        let saved = try roller.savedState(rerolled)
        #expect(saved.lockKeys == ["race", "gender", "name", "STR"])
        let back = try roller.rebuild(code: saved.code, lockKeys: saved.lockKeys)
        #expect(back.member.character == rerolled.character)
        #expect(back.member.locks == rerolled.locks)
        // And it re-rolls the same way after coming back
        var a = CountingSeeds(state: 5), b = CountingSeeds(state: 5)
        #expect(try roller.reroll(back.member, using: &a).character == roller.reroll(rerolled, using: &b).character)
    }

    @Test func lockingWithoutRerollingKeepsTheCode() throws {
        var member = try party()[1]
        let before = try roller.shareCode(member)
        member.toggleLock(.ability(.DEX))
        member.toggleLock(.gender)
        #expect(try roller.shareCode(member) == before)
    }

    @Test func lockKeysRoundTrip() {
        let all: [LockableField] = [.race, .className, .gender, .name] + Ability.allCases.map { .ability($0) }
        for f in all { #expect(LockableField(storageKey: f.storageKey) == f) }
        #expect(LockableField(storageKey: "XYZ") == nil)
    }

    @Test func shareTextNamesTheCharacterAndCode() throws {
        let member = try party()[2]
        let code = try roller.shareCode(member)
        let text = ShareText.message(member, code: code)
        #expect(text.hasPrefix(member.character.name + ", "))
        #expect(text.contains(code) && text.contains("Party Roller"))
        // Someone pasting the whole message gets the same character
        #expect(try roller.rebuild(code: text).member.character == member.character)
    }

    @Test func rosterSearch() {
        let s = SavedCharacterState(code: "x", notes: "Met them in Phlân", name: "Wren",
                                    summary: "Elf Fighter/Mage 9/10 · HP 33 · AC 4")
        #expect(RosterSearch.matches(s, query: ""))
        #expect(RosterSearch.matches(s, query: "wren elf"))
        #expect(RosterSearch.matches(s, query: "phlan"))
        #expect(!RosterSearch.matches(s, query: "dwarf"))
    }

    @Test func badCodesSayWhy() {
        #expect(throws: ShareCodeError.typo) { try roller.rebuild(code: "2E-04CV-8TMJ-45GM-HB4S-M9") }
        #expect(throws: ShareCodeError.notACode) { try roller.rebuild(code: "hello") }
    }
}
