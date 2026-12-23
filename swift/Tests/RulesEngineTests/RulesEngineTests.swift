import Foundation
import Testing
@testable import RulesEngine

@Suite struct DiceTests {
    @Test func splitMix64ReferenceValues() {
        var d = Dice(seed: UInt64(0))
        #expect([d.next64(), d.next64(), d.next64()] == [0xE220_A839_7B1D_CDAF, 0x6E78_9E6A_A1B9_65F4, 0x06C4_5D18_8009_454F])
    }

    @Test func diceStayInRangeAndCoverIt() {
        var d = Dice(seed: UInt64(12345))
        let rolls = (0..<6000).map { _ in d.randint(1, 6) }
        #expect(Set(rolls) == [1, 2, 3, 4, 5, 6])
    }

    @Test func negativeSeedWrapsLikePython() {
        var a = Dice(seed: -1)
        var b = Dice(seed: UInt64.max)
        #expect(a.next64() == b.next64())
    }

    @Test func rollReadsNdS() throws {
        var d = Dice(seed: UInt64(7))
        for _ in 0..<500 {
            let r = try d.roll("3d6")
            #expect((3...18).contains(r))
        }
        #expect(throws: RulesError.self) { try d.roll("three") }
    }
}

@Suite struct RulesDataTests {
    @Test func everyTableLoads() {
        let r = Fixtures.rules
        #expect(r.races.order.count == 7)
        #expect(r.classes.count == 11)
        #expect(r.combinations.count == 26)
        #expect(Set(r.groups.keys) == ["warrior", "priest", "rogue", "wizard"])
        #expect(r.spells.mythoi.count == 16)
        #expect(r.names.male.count > 100 && r.names.female.count > 100)
    }

    @Test func nameListsIgnoreLineEndingsAndBlankLines() {
        #expect(RulesData.Names.parse("\u{FEFF}Ann\r\n\r\n Bo \rCy\n") == ["Ann", "Bo", "Cy"])
    }

    @Test func phbTablesSpotCheck() throws {
        let r = Fixtures.rules
        #expect(r.groups["warrior"]?.thac0[9] == 11)                                 // fighter level 10
        #expect(try r.abilities.int(.CON, "hit_point_adjustment_warrior", "18") == 4)
        #expect(try r.abilities.value(.STR, "hit_probability", "18/00") == .int(3))
        #expect(r.classes["Fighter"]?.levelLimits["Dwarf"] == 15)
    }
}

@Suite struct EngineTests {
    let engine = Fixtures.engine

    @Test func sameSeedSameCharacter() throws {
        let a = try engine.generateCharacter(CharacterRequest(seed: 99, level: 7))
        let b = try engine.generateCharacter(CharacterRequest(seed: 99, level: 7))
        let c = try engine.generateCharacter(CharacterRequest(seed: 100, level: 7))
        #expect(a == b)
        #expect(a != c)
    }

    @Test func requestsAreHonoured() throws {
        let c = try engine.generateCharacter(CharacterRequest(seed: 4242, level: 10, race: "Elf", className: "Fighter/Mage"))
        #expect(c.race == "Elf")
        #expect(c.className == "Fighter/Mage")
        #expect(c.classLevels.map(\.className) == ["Fighter", "Mage"])
        #expect(c.classLevels.map(\.level) == [9, 10])                 // experience split evenly
        #expect(c.classFeatures["Fighter"]?.specialistAttacks == .some(nil))
    }

    @Test func racialLevelLimit() throws {
        let c = try engine.generateCharacter(CharacterRequest(seed: 5, level: 20, race: "Dwarf", className: "Fighter"))
        #expect(c.classLevels.first?.level == 15)
        #expect(c.classLevels.first?.limitedByRace == true)
    }

    @Test(arguments: [
        (CharacterRequest(seed: 1, level: 0), "Character level can only be 1-20"),
        (CharacterRequest(seed: 1, level: 21), "Character level can only be 1-20"),
        (CharacterRequest(seed: 1, race: "Orc"), "Race Orc is not a valid option."),
        (CharacterRequest(seed: 1, className: "Monk"), "Class Monk is not a valid option."),
        (CharacterRequest(seed: 1, race: "Dwarf", className: "Mage"), "Dwarf Mage is not a valid option."),
    ])
    func badRequestsExplainThemselves(_ request: CharacterRequest, _ message: String) {
        #expect(throws: RulesError.invalidRequest(message)) { try engine.generateCharacter(request) }
    }

    @Test func everyClassAtEveryLevelFollowsTheRules() throws {
        let r = Fixtures.rules
        var seed: UInt64 = 1
        for className in r.combinations.keys.sorted() {
            for level in 1...20 {
                let c = try engine.generateCharacter(CharacterRequest(seed: seed, level: level, className: className))
                seed += 1
                #expect(c.hitPoints >= 1)
                #expect((1...20).contains(c.thac0))
                #expect(r.races.races[c.race]?.classes.contains(className) == true)
                #expect(r.races.races[c.race]?.alignments.contains(c.alignment) == true)
                for cl in c.classLevels {
                    #expect(cl.level <= level)
                    #expect(r.classes[cl.className]?.alignments.contains(c.alignment) == true)
                    if let limit = cl.racialLimit { #expect(cl.level <= limit) }
                }
            }
        }
    }

    @Test func charactersEncodeToTheCorpusKeys() throws {
        let c = try engine.generateCharacter(CharacterRequest(seed: 1000))
        guard case .object(let o) = try Fixtures.json(c) else { Issue.record("not an object"); return }
        #expect(Set(o.keys) == [
            "schema", "seed", "request", "name", "gender", "race", "class", "levels", "experience",
            "limited_by_race", "alignment", "height_inches", "weight_pounds", "age", "rolled_abilities",
            "abilities", "exceptional_strength", "ability_modifiers", "hit_points", "thac0", "armor",
            "armor_base_ac", "armor_class", "saving_throws", "poison_save_bonus", "weapon_proficiency_slots",
            "nonweapon_proficiency_slots", "special_abilities", "class_features",
        ])
    }
}
