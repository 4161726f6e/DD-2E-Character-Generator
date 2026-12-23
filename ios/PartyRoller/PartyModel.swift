import Foundation
import Observation
import RollerKit
import RulesEngine

/// The app's state. It only holds values and hands the work to RollerKit, which is
/// where the logic and its tests live.
@MainActor @Observable
final class PartyModel {
    let roller: PartyRoller?
    /// Set when the bundled rules could not be read; the roll screen shows it.
    let loadError: String?
    var options = RollOptions(count: 4, level: 1)
    private(set) var party: [PartyMember] = []
    private(set) var isRolling = false
    var errorMessage: String?

    init(roller: PartyRoller?, loadError: String?) {
        self.roller = roller
        self.loadError = loadError
    }

    /// Reads rules/ and the two name lists from the app bundle.
    static func load() -> PartyModel {
        do {
            guard let resources = Bundle.main.resourceURL else { throw RulesError.badData("The app has no resources folder") }
            let rules = try RulesData(rulesDirectory: resources.appendingPathComponent("rules"), namesDirectory: resources)
            return PartyModel(roller: PartyRoller(rules: rules), loadError: nil)
        } catch {
            return PartyModel(roller: nil, loadError: "The rules could not be loaded: \(error)")
        }
    }

    var races: [String] { roller.map { RollChoices.races($0.engine.rules) } ?? [] }

    var classes: [String] { roller.map { RollChoices.classes($0.engine.rules, race: options.race) } ?? [] }

    func setRace(_ race: String?) {
        guard let rules = roller?.engine.rules else { return }
        options.setRace(race, rules: rules)
    }

    func member(_ id: UUID) -> PartyMember? { party.first { $0.id == id } }

    /// Rolls a new party away from the main thread; a hard request can take many tries.
    func roll() {
        guard let roller, !isRolling else { return }
        let options = self.options
        isRolling = true
        errorMessage = nil
        Task {
            do {
                party = try await Task.detached { try roller.rollParty(options) }.value
            } catch {
                errorMessage = Self.message(error)
            }
            isRolling = false
        }
    }

    /// Re-rolls one character, keeping its locks and its place in the party.
    func reroll(_ id: UUID) {
        guard let roller, !isRolling, let member = member(id) else { return }
        isRolling = true
        errorMessage = nil
        Task {
            do {
                let fresh = try await Task.detached { try roller.reroll(member) }.value
                if let i = party.firstIndex(where: { $0.id == id }) { party[i] = fresh }
            } catch {
                errorMessage = Self.message(error)
            }
            isRolling = false
        }
    }

    /// Shows the fixed screenshot party (see ScreenshotDemo); used only in screenshot mode.
    func showScreenshotParty(_ party: [PartyMember]) {
        options = ScreenshotDemo.options
        self.party = party
    }

    func toggleLock(_ field: LockableField, on id: UUID) {
        guard let i = party.firstIndex(where: { $0.id == id }) else { return }
        party[i].toggleLock(field)
    }

    // MARK: Saving, share codes and the PDF sheet (week 5)

    /// Letter in the US and the other regions that use it, A4 elsewhere.
    var paper: PaperSize { PaperSize.forRegion(Locale.current.region?.identifier) }

    func shareCode(_ member: PartyMember) -> String? { try? roller?.shareCode(member) }

    func savedState(_ member: PartyMember, notes: String = "") -> SavedCharacterState? {
        try? roller?.savedState(member, notes: notes)
    }

    func pdfFile(_ member: PartyMember, notes: String) -> SheetPDFFile {
        SheetPDFFile(member: member,
                     extras: SheetExtras(shareCode: shareCode(member), notes: notes, appName: AppInfo.name),
                     paper: paper)
    }

    /// Rebuilds a character from a share code, or says why the code can't be read.
    func rebuild(code: String, lockKeys: [String] = []) -> Result<RebuiltCharacter, Error> {
        guard let roller else { return .failure(RulesError.badData(loadError ?? "The rules are not loaded.")) }
        return Result { try roller.rebuild(code: code, lockKeys: lockKeys) }
    }

    /// Re-rolls a saved character away from the main thread, keeping its locks.
    func reroll(saved member: PartyMember) async throws -> PartyMember {
        guard let roller else { throw RulesError.badData(loadError ?? "The rules are not loaded.") }
        return try await Task.detached { try roller.reroll(member) }.value
    }

    static func message(_ error: Error) -> String {
        if let e = error as? ShareCodeError { return e.description }
        return (error as? RulesError)?.description ?? error.localizedDescription
    }
}
