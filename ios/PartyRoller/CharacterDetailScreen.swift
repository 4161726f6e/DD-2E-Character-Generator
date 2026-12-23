import SwiftUI
import SwiftData
import RollerKit

/// A rolled character: the whole sheet, with a lock on each field that can be kept,
/// Re-roll for everything left unlocked, and a menu to save it, share its code or
/// export the PDF sheet.
struct CharacterDetailScreen: View {
    let model: PartyModel
    let memberID: UUID
    @Environment(\.modelContext) private var context
    @State private var savedMessage: String?

    var body: some View {
        if let member = model.member(memberID) {
            List {
                Section {
                    Text(CharacterSheet(member.character).subtitle).foregroundStyle(.secondary)
                    if let message = model.errorMessage { Text(message).foregroundStyle(.red) }
                    if let savedMessage { Label(savedMessage, systemImage: "checkmark.circle").foregroundStyle(.green) }
                }
                CharacterSheetSections(member: member) { model.toggleLock($0, on: memberID) }
                Section {
                    if let code = model.shareCode(member) {
                        LabeledContent("Share code", value: code).font(.footnote).textSelection(.enabled)
                    }
                    Text("Seed \(String(member.character.seed))").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(member.character.name)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Re-roll") {
                        savedMessage = nil
                        model.reroll(memberID)
                    }
                    .disabled(model.isRolling)
                }
                ToolbarItem(placement: .secondaryAction) {
                    CharacterShareMenu(model: model, member: member) { save(member) }
                }
            }
        } else {
            ContentUnavailableView("No character", systemImage: "person.crop.circle.badge.questionmark")
        }
    }

    private func save(_ member: PartyMember) {
        guard let state = model.savedState(member) else { return }
        context.insert(SavedCharacter(state))
        savedMessage = "Saved \(member.character.name) to the roster."
    }
}
