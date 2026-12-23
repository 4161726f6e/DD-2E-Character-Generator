import SwiftUI
import SwiftData
import RollerKit

/// A saved character: its notes, the full sheet with locks, Re-roll (which replaces
/// the saved character), and the share menu.
struct SavedCharacterScreen: View {
    let model: PartyModel
    @Bindable var record: SavedCharacter
    @State private var member: PartyMember?
    @State private var rulesMatch = true
    @State private var errorMessage: String?
    @State private var isRolling = false

    var body: some View {
        List {
            if let errorMessage {
                Section { Text(errorMessage).foregroundStyle(.red) }
            }
            if !rulesMatch {
                Section { Text(RebuiltCharacter.otherRulesNote).foregroundStyle(.orange) }
            }
            Section("Notes") {
                TextField("Notes for this character", text: $record.notes, axis: .vertical)
                    .lineLimit(3...12)
            }
            if let member {
                CharacterSheetSections(member: member) { toggle($0) }
                Section {
                    LabeledContent("Share code", value: record.code).font(.footnote).textSelection(.enabled)
                    Text("Saved \(record.created.formatted(date: .abbreviated, time: .shortened))")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(record.name)
        .onChange(of: record.notes) { record.updated = .now }
        .task(id: record.code) { load() }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Re-roll") { reroll() }.disabled(member == nil || isRolling)
            }
            if let member {
                ToolbarItem(placement: .secondaryAction) {
                    CharacterShareMenu(model: model, member: member, notes: record.notes)
                }
            }
        }
    }

    private func load() {
        switch model.rebuild(code: record.code, lockKeys: record.lockKeys) {
        case .success(let rebuilt):
            member = rebuilt.member
            rulesMatch = rebuilt.rulesMatch
            errorMessage = nil
        case .failure(let error):
            member = nil
            errorMessage = PartyModel.message(error)
        }
    }

    private func toggle(_ field: LockableField) {
        guard var m = member else { return }
        m.toggleLock(field)
        member = m
        record.lockKeys = m.lockKeys
        record.updated = .now
    }

    private func reroll() {
        guard let current = member else { return }
        isRolling = true
        errorMessage = nil
        Task {
            do {
                let fresh = try await model.reroll(saved: current)
                if let state = model.savedState(fresh, notes: record.notes) {
                    member = fresh
                    rulesMatch = true
                    record.update(state)
                }
            } catch {
                errorMessage = PartyModel.message(error)
            }
            isRolling = false
        }
    }
}
