import SwiftUI
import RollerKit

/// Week 4's character detail screen: the whole sheet, with a lock on each field
/// that can be kept, and a button that re-rolls everything left unlocked.
struct CharacterDetailScreen: View {
    let model: PartyModel
    let memberID: UUID

    var body: some View {
        if let member = model.member(memberID) {
            let sheet = CharacterSheet(member.character)
            List {
                Section {
                    Text(sheet.subtitle).foregroundStyle(.secondary)
                    if let message = model.errorMessage { Text(message).foregroundStyle(.red) }
                }
                ForEach(sheet.sections) { section in
                    Section {
                        ForEach(section.rows) { row in
                            SheetRowView(row: row, locked: row.lock.map { member.isLocked($0) } ?? false) {
                                if let field = row.lock { model.toggleLock(field, on: memberID) }
                            }
                        }
                    } header: {
                        Text(section.title)
                    } footer: {
                        if let footer = section.footer { Text(footer) }
                    }
                }
                Section {
                    Text("Seed \(String(member.character.seed))").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(sheet.title)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Re-roll") { model.reroll(memberID) }
                        .disabled(model.isRolling)
                }
            }
        } else {
            ContentUnavailableView("No character", systemImage: "person.crop.circle.badge.questionmark")
        }
    }
}

private struct SheetRowView: View {
    let row: SheetRow
    let locked: Bool
    let toggle: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.label).font(.subheadline).foregroundStyle(.secondary)
                Text(row.value)
                if let detail = row.detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer()
            if row.lock != nil {
                Button(action: toggle) {
                    Image(systemName: locked ? "lock.fill" : "lock.open")
                        .foregroundStyle(locked ? Color.accentColor : Color.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(locked ? "Unlock \(row.label)" : "Lock \(row.label)")
            }
        }
    }
}
