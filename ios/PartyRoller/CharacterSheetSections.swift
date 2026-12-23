import SwiftUI
import UIKit
import RollerKit

/// The sheet's sections with a lock on each field that can be kept. Shared by the
/// party's detail screen and a saved character's screen.
struct CharacterSheetSections: View {
    let member: PartyMember
    let toggle: (LockableField) -> Void

    var body: some View {
        let sheet = CharacterSheet(member.character)
        ForEach(sheet.sections) { section in
            Section {
                ForEach(section.rows) { row in
                    SheetRowView(row: row, locked: row.lock.map { member.isLocked($0) } ?? false) {
                        if let field = row.lock { toggle(field) }
                    }
                }
            } header: {
                Text(section.title)
            } footer: {
                if let footer = section.footer { Text(footer) }
            }
        }
    }
}

/// Share code, PDF sheet and (for a rolled character) save, in one menu.
struct CharacterShareMenu: View {
    let model: PartyModel
    let member: PartyMember
    var notes = ""
    var save: (() -> Void)?

    var body: some View {
        Menu {
            if let save {
                Button(action: save) { Label("Save to roster", systemImage: "tray.and.arrow.down") }
            }
            if let code = model.shareCode(member) {
                ShareLink(item: ShareText.message(member, code: code),
                          subject: Text(member.character.name),
                          preview: SharePreview("Share code for \(member.character.name)")) {
                    Label("Share code", systemImage: "number")
                }
                Button {
                    UIPasteboard.general.string = code
                } label: {
                    Label("Copy code", systemImage: "doc.on.doc")
                }
            }
            ShareLink(item: model.pdfFile(member, notes: notes),
                      preview: SharePreview("\(member.character.name) character sheet")) {
                Label("PDF character sheet", systemImage: "doc.richtext")
            }
        } label: {
            Label("Share", systemImage: "square.and.arrow.up")
        }
    }
}

struct SheetRowView: View {
    let row: SheetRow
    let locked: Bool
    let toggle: () -> Void

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.label).font(.subheadline).foregroundStyle(.secondary)
                Text(row.value)
                if let detail = row.detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(row.spokenLabel)
            .accessibilityValue(row.spokenValue)
            Spacer(minLength: 8)
            if row.lock != nil {
                Button(action: toggle) {
                    Image(systemName: locked ? "lock.fill" : "lock.open")
                        .foregroundStyle(locked ? Color.accentColor : Color.secondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(locked ? "Unlock \(row.spokenLabel)" : "Lock \(row.spokenLabel)")
                .accessibilityAddTraits(locked ? .isSelected : [])
            }
        }
    }
}
