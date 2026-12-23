import SwiftUI
import SwiftData
import RollerKit

/// Rebuilds a friend's character from a share code: paste the code, or a whole message
/// holding one, see who it is, and save it to the roster.
struct EnterCodeScreen: View {
    let model: PartyModel
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var rebuilt: RebuiltCharacter?
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                TextField("2E-…", text: $text, axis: .vertical)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .lineLimit(1...4)
                    .accessibilityLabel("Share code")
                PasteButton(payloadType: String.self) { strings in
                    if let first = strings.first { text = first }
                }
            } footer: {
                Text("Paste a share code, or the whole message it came in.")
            }
            if let problem {
                Section { ProblemText(message: problem) }
            }
            if let rebuilt {
                let member = rebuilt.member
                Section("Character") {
                    CharacterListRow(name: member.character.name, summary: member.summary,
                                     spokenSummary: member.spokenSummary)
                    if !rebuilt.rulesMatch {
                        ProblemText(message: RebuiltCharacter.otherRulesNote, tint: .orange).font(.footnote)
                    }
                    Button("Save to roster") { save(member) }
                }
            }
        }
        .navigationTitle("Enter share code")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: text) { read() }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        }
    }

    private func read() {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            rebuilt = nil
            problem = nil
            return
        }
        switch model.rebuild(code: text) {
        case .success(let r):
            rebuilt = r
            problem = nil
        case .failure(let error):
            rebuilt = nil
            problem = PartyModel.message(error)
        }
    }

    private func save(_ member: PartyMember) {
        guard let state = model.savedState(member) else { return }
        context.insert(SavedCharacter(state))
        dismiss()
    }
}
