import Foundation
import Testing
import RulesEngine
@testable import RollerKit

@Suite struct AppInfoTests {
    @Test func versionLine() {
        #expect(AppInfo.versionLine(shortVersion: "1.0", build: "3") == "Version 1.0 (3)")
        #expect(AppInfo.versionLine(shortVersion: "1.0", build: "1.0") == "Version 1.0")
        #expect(AppInfo.versionLine(shortVersion: "1.0", build: nil) == "Version 1.0")
        #expect(AppInfo.versionLine(shortVersion: nil, build: "3") == "Version unknown")
    }

    @Test func notAffiliatedWordingMatchesTheSheet() {
        for text in [AppInfo.notAffiliated, SheetExtras.notAffiliated] {
            #expect(text.lowercased().contains("not affiliated with"))
            #expect(text.contains("Wizards of the Coast"))
        }
        #expect(AppInfo.sourceURL.scheme == "https")
    }
}

@Suite struct SpokenTests {
    @Test func shortFormsBecomeWords() {
        #expect(Spoken.text("5′ 7″") == "5 feet 7 inches")
        #expect(Spoken.text("18/00") == "18, exceptional strength 00")
        #expect(Spoken.text("18") == "18")
        #expect(Spoken.text("Hit +1 · Damage +3 · Weight allowance 135 lb") == "Hit +1, Damage +3, Weight allowance 135 pounds")
        #expect(Spoken.text("64,000 XP, Elf limit 11") == "64,000 experience points, Elf limit 11")
        #expect(Spoken.text("HP per die +2 · System shock 95%") == "hit points per die +2, System shock 95%")
        #expect(Spoken.text("Reaction +2 · Missile +2 · AC -3") == "Reaction +2, Missile +2, armor class -3")
        #expect(Spoken.text("THAC0") == "THAC0, to hit armor class 0")
        #expect(Spoken.text("×3") == "times 3")
        #expect(Spoken.text("Find/remove traps") == "Find or remove traps")
        #expect(Spoken.text("Fighter/Mage/Thief") == "Fighter Mage Thief")
        #expect(Spoken.text("Melee 3/2") == "Melee 3/2")
    }

    @Test func rowsReadValueThenDetail() {
        let row = SheetRow("Armor class", "4", detail: "Chain mail, base 5")
        #expect(row.spokenLabel == "Armor class")
        #expect(row.spokenValue == "4. Chain mail, base 5")
        #expect(SheetRow("THAC0", "14").spokenLabel == "THAC0, to hit armor class 0")
        #expect(SheetRow("Weight", "150 lb").spokenValue == "150 pounds")
    }

    @Test func summariesReadAsSentences() throws {
        var rng = ScreenshotDemo.SplitMix64(state: ScreenshotDemo.seed)
        let party = try Fixtures.roller.rollParty(ScreenshotDemo.options, using: &rng)
        for member in party {
            let spoken = member.spokenSummary
            #expect(!spoken.contains("·") && !spoken.contains("HP") && !spoken.contains("/"))
            #expect(spoken.contains("\(member.character.hitPoints) hit points"))
            // The roster reads its stored summary the same way.
            #expect(Spoken.savedSummary(member.summary) == spoken)
        }
        let multi = try #require(party.first { $0.character.classLevels.count == 2 })
        let levels = multi.character.classLevels.map { String($0.level) }
        #expect(multi.spokenSummary.contains("levels \(levels[0]) and \(levels[1])"))
        #expect(Spoken.list(["1", "2", "3"]) == "1, 2 and 3")
    }

    @Test func everySheetRowHasWordsForVoiceOver() throws {
        let party = try ScreenshotDemo.party(Fixtures.roller)
        for member in party {
            for section in CharacterSheet(member.character).sections {
                for row in section.rows {
                    #expect(!row.spokenLabel.isEmpty && !row.spokenValue.isEmpty)
                    #expect(!row.spokenValue.contains("·") && !row.spokenValue.contains("″"))
                }
            }
        }
    }
}

@Suite struct ScreenshotDemoTests {
    @Test func readsTheLaunchArgument() {
        #expect(ScreenshotDemo.screen(arguments: ["app", "-ScreenshotScreen", "detail"]) == .detail)
        #expect(ScreenshotDemo.screen(arguments: ["app", "-ScreenshotScreen", "Roster"]) == .roster)
        #expect(ScreenshotDemo.screen(arguments: ["app", "-ScreenshotScreen"]) == nil)
        #expect(ScreenshotDemo.screen(arguments: ["app", "-ScreenshotScreen", "nope"]) == nil)
        #expect(ScreenshotDemo.screen(arguments: ["app"]) == nil)
    }

    @Test func partyIsFixedAndVaried() throws {
        let a = try ScreenshotDemo.party(Fixtures.roller)
        let b = try ScreenshotDemo.party(Fixtures.roller)
        #expect(a.map(\.character) == b.map(\.character))
        #expect(a.count == 5)
        #expect(Set(a.map(\.character.className)).count >= 4)
        #expect(Set(a.map(\.character.race)).count >= 3)
        // The detail screenshot shows the first character: a multiclass one, so the
        // screenshot shows two class sections.
        #expect(a[0].character.classLevels.count == 2)
    }

    @Test func rosterComesBackFromItsCodes() throws {
        let roster = try ScreenshotDemo.roster(Fixtures.roller)
        let party = try ScreenshotDemo.party(Fixtures.roller)
        #expect(roster.count == party.count)
        for (state, member) in zip(roster, party) {
            let back = try Fixtures.roller.rebuild(code: state.code)
            #expect(back.member.character == member.character)
        }
        #expect(roster.contains { !$0.notes.isEmpty })
    }
}
