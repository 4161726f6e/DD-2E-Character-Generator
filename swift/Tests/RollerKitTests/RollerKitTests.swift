import Foundation
import Testing
import RulesEngine
@testable import RollerKit

enum Fixtures {
    static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let rules: RulesData = {
        do { return try RulesData(rulesDirectory: repoRoot.appendingPathComponent("rules")) }
        catch { fatalError("Could not load rules: \(error)") }
    }()
    static let roller = PartyRoller(rules: rules)
}

/// A fixed seed source, so party tests are repeatable.
struct CountingSeeds: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 { state &+= 0x9E37_79B9_7F4A_7C15; return state }
}

@Suite struct RollOptionsTests {
    let rules = Fixtures.rules

    @Test func countAndLevelStayInRange() {
        #expect(RollOptions(count: 0).count == 1)
        #expect(RollOptions(count: 20).count == 8)
        #expect(RollOptions(level: 0).level == 1)
        #expect(RollOptions(level: 30).level == 20)
    }

    @Test func classChoicesFollowTheRace() {
        let all = RollChoices.classes(rules, race: nil)
        #expect(all.first == "Fighter" && all.contains("Fighter/Mage/Thief") && Set(all).count == all.count)
        #expect(RollChoices.classes(rules, race: "Dwarf").allSatisfy { rules.races.races["Dwarf"]!.classes.contains($0) })
        #expect(!RollChoices.classes(rules, race: "Dwarf").contains("Paladin"))
    }

    @Test func changingRaceClearsAClassItCantTake() {
        var o = RollOptions()
        o.setClass("Paladin")
        o.setRace("Human", rules: rules)
        #expect(o.className == "Paladin")
        o.setRace("Dwarf", rules: rules)
        #expect(o.className == nil && o.race == "Dwarf")
    }
}

@Suite struct PartyTests {
    let roller = Fixtures.roller

    @Test func rollsTheRequestedParty() throws {
        var o = RollOptions(count: 8, level: 7)
        o.setRace("Elf", rules: Fixtures.rules)
        o.setClass("Fighter/Mage")
        var seeds = CountingSeeds(state: 1)
        let party = try roller.rollParty(o, using: &seeds)
        #expect(party.count == 8)
        #expect(Set(party.map(\.id)).count == 8)
        #expect(party.allSatisfy { $0.character.race == "Elf" && $0.character.className == "Fighter/Mage" })
        #expect(party.allSatisfy { $0.character.requestedLevel == 7 })
    }

    @Test func aPartyIsRebuiltFromItsRequests() throws {
        var seeds = CountingSeeds(state: 99)
        for m in try roller.rollParty(RollOptions(count: 8, level: 12), using: &seeds) {
            #expect(try roller.rebuild(m.request) == m.character)
        }
    }

    @Test func rerollKeepsLockedFieldsAndThePlace() throws {
        var seeds = CountingSeeds(state: 5)
        var m = try roller.rollParty(RollOptions(count: 1, level: 9), using: &seeds)[0]
        m.toggleLock(.race)
        m.toggleLock(.className)
        m.toggleLock(.name)
        m.toggleLock(.ability(.STR))
        for _ in 0..<50 {
            let r = try roller.reroll(m, using: &seeds)
            #expect(r.id == m.id && r.locks == m.locks)
            #expect(r.character.race == m.character.race && r.character.className == m.character.className)
            #expect(r.character.name == m.character.name && r.character.gender == m.character.gender)
            #expect(r.character.rolledAbilities.STR == m.character.rolledAbilities.STR)
            #expect(r.character.requestedLevel == 9)
            #expect(try roller.rebuild(r.request) == r.character)
        }
    }

    @Test func unlockedRerollsChange() throws {
        var seeds = CountingSeeds(state: 11)
        let m = try roller.rollParty(RollOptions(count: 1), using: &seeds)[0]
        let names = try (0..<20).map { _ in try roller.reroll(m, using: &seeds).character.name }
        #expect(Set(names).count > 10)
    }

    @Test func nameLockTakesTheGenderWithIt() throws {
        var seeds = CountingSeeds(state: 3)
        var m = try roller.rollParty(RollOptions(count: 1), using: &seeds)[0]
        m.toggleLock(.name)
        #expect(m.isLocked(.name) && m.isLocked(.gender))
        m.toggleLock(.name)
        #expect(!m.isLocked(.name) && m.isLocked(.gender))
        m.toggleLock(.name)
        m.toggleLock(.gender)
        #expect(!m.isLocked(.name) && !m.isLocked(.gender))
    }

    @Test func impossibleLocksAreReported() throws {
        // A Paladin needs 17 charisma, so a locked 10 can never be rolled.
        let bad = CharacterRequest(seed: 1, className: "Paladin", locks: CharacterLocks(abilities: [.CHA: 10]))
        let start = ContinuousClock.now
        #expect(throws: RulesError.invalidRequest("Could not roll a character that meets the request.")) {
            try roller.rebuild(bad)
        }
        print("Giving up on an impossible request (debug build): \(ContinuousClock.now - start)")
    }

    @Test func lockProblemsAreCaughtBeforeRolling() throws {
        func problem(_ race: String?, _ cls: String?, _ locks: [Ability: Int]) -> String? {
            roller.lockProblem(CharacterRequest(seed: 1, race: race, className: cls, locks: CharacterLocks(abilities: locks)))
        }
        #expect(problem(nil, "Paladin", [.CHA: 10]) == "A Paladin can't have CHA 10.")
        #expect(problem("Human", "Paladin", [.CHA: 17]) == nil)
        #expect(problem("Dwarf", nil, [.CON: 10]) == "A Dwarf can't have CON 10.")
        #expect(problem(nil, nil, [.STR: 3, .CON: 3]) == nil)            // a human can
        #expect(problem(nil, "Fighter", [.STR: 8]) == nil)              // a half-orc's +1 makes 9
        #expect(problem(nil, nil, [:]) == nil)

        var seeds = CountingSeeds(state: 4)
        var o = RollOptions(count: 1)
        o.setClass("Paladin")
        var m = try roller.rollParty(o, using: &seeds)[0]
        m.toggleLock(.ability(.CHA))
        #expect(throws: Never.self) { try roller.reroll(m, using: &seeds) }
    }

    /// The plan's bar is a party of 8 in under a second on a phone. Level 20 is the
    /// slowest level; this runs in a debug build, which is several times slower than the app's.
    @Test func aPartyOfEightAtLevel20IsFast() throws {
        var seeds = CountingSeeds(state: 42)
        let start = ContinuousClock.now
        for _ in 0..<10 { _ = try roller.rollParty(RollOptions(count: 8, level: 20), using: &seeds) }
        let perParty = (ContinuousClock.now - start) / 10
        print("Party of 8 at level 20 (debug build): \(perParty)")
        #expect(perParty < .milliseconds(250))
    }

    @Test func summaryLine() throws {
        var seeds = CountingSeeds(state: 2)
        var o = RollOptions(count: 1, level: 10)
        o.setRace("Elf", rules: Fixtures.rules)
        o.setClass("Fighter/Mage")
        let m = try roller.rollParty(o, using: &seeds)[0]
        let c = m.character
        #expect(m.summary == "Elf Fighter/Mage \(c.classLevels[0].level)/\(c.classLevels[1].level) · HP \(c.hitPoints) · AC \(c.armorClass)")
    }
}

@Suite struct SheetTests {
    let engine = Fixtures.roller.engine

    func sheet(_ request: CharacterRequest) throws -> (Character, CharacterSheet) {
        let c = try engine.generateCharacter(request)
        return (c, CharacterSheet(c))
    }

    func row(_ s: CharacterSheet, _ section: String, _ label: String) -> SheetRow? {
        s.sections.first { $0.title == section }?.rows.first { $0.label == label }
    }

    @Test func everyCharacterGivesACompleteSheet() throws {
        for (i, c) in Fixtures.rules.races.order.enumerated() {
            for cls in RollChoices.classes(Fixtures.rules, race: c) {
                for level in [1, 9, 20] {
                    let (ch, s) = try sheet(CharacterRequest(seed: UInt64(i * 1000 + level), level: level, race: c, className: cls))
                    #expect(s.title == ch.name)
                    #expect(s.sections.map(\.title).starts(with: ["Character", "Abilities", "Combat", "Saving throws"]))
                    #expect(s.sections.last?.title == "Proficiencies")
                    #expect(s.sections.allSatisfy { !$0.rows.isEmpty })
                    #expect(s.sections.allSatisfy { sec in sec.rows.allSatisfy { !$0.value.isEmpty } })
                    let labels = s.sections.flatMap { sec in sec.rows.map { "\(sec.title)/\($0.label)" } }
                    #expect(Set(labels).count == labels.count, "duplicate rows for \(c) \(cls)")
                }
            }
        }
    }

    @Test func locksSitOnTheRightRows() throws {
        let (_, s) = try sheet(CharacterRequest(seed: 3, level: 4))
        #expect(row(s, "Character", "Name")?.lock == .name)
        #expect(row(s, "Character", "Race")?.lock == .race)
        #expect(row(s, "Abilities", "Wisdom")?.lock == .ability(.WIS))
        #expect(row(s, "Combat", "THAC0")?.lock == nil)
    }

    @Test func combatAndSavesMatchTheCharacter() throws {
        let (c, s) = try sheet(CharacterRequest(seed: 4242, level: 10, race: "Elf", className: "Fighter/Mage"))
        #expect(row(s, "Combat", "Hit points")?.value == String(c.hitPoints))
        #expect(row(s, "Combat", "THAC0")?.value == String(c.thac0))
        #expect(row(s, "Combat", "Armor class")?.detail == "\(c.armor), base \(c.armorBaseAC)")
        #expect(row(s, "Saving throws", "Spell")?.value == String(c.savingThrows.spell))
        #expect(row(s, "Character", "Fighter level") != nil && row(s, "Character", "Mage level") != nil)
        #expect(row(s, "Mage", "Wizard spells")?.value.hasPrefix("1st ") == true)
    }

    @Test func exceptionalStrengthIsShownTheWayPlayersWriteIt() throws {
        for seed in UInt64(0)..<400 {
            let (c, s) = try sheet(CharacterRequest(seed: seed, level: 1, race: "Human", className: "Fighter",
                                                    locks: CharacterLocks(abilities: [.STR: 18])))
            let value = row(s, "Abilities", "Strength")!.value
            if c.exceptionalStrength == 100 { #expect(value == "18/00") }
            else { #expect(value == "18/" + (c.exceptionalStrength < 10 ? "0" : "") + String(c.exceptionalStrength)) }
        }
    }

    @Test func thiefSkillsReadAsWords() throws {
        let (c, s) = try sheet(CharacterRequest(seed: 9, level: 5, race: "Halfling", className: "Thief"))
        #expect(row(s, "Thief", "Find/remove traps") != nil)
        #expect(row(s, "Thief", "Pick pockets")?.value == "\(c.classFeatures["Thief"]!.thiefSkills!.first!.percent)%")
        #expect(row(s, "Thief", "Backstab")?.value.hasPrefix("×") == true)
    }

    @Test func formatting() {
        #expect(CharacterSheet.spellSlots([4, 3, 1, 0, 0]) == "1st 4 · 2nd 3 · 3rd 1")
        #expect(CharacterSheet.spellSlots([0, 0]) == nil)
        #expect(CharacterSheet.grouped(1_250_000) == "1,250,000")
        #expect(CharacterSheet.grouped(0) == "0")
        #expect(CharacterSheet.humanize("hide_in_shadows") == "Hide in shadows")
        #expect(CharacterSheet.formatted(.int(-2), .signed) == "-2")
        #expect(CharacterSheet.formatted(.int(0), .noneIfZero) == nil)
    }
}
