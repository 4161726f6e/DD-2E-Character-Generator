import SwiftUI
import SwiftData
import RollerKit

/// The saved roster: search, open, duplicate and delete, and add a character from a
/// share code.
struct RosterScreen: View {
    let model: PartyModel
    @Environment(\.modelContext) private var context
    @Query(sort: \SavedCharacter.updated, order: .reverse) private var saved: [SavedCharacter]
    @State private var search = ""
    @State private var enteringCode = false

    private var shown: [SavedCharacter] {
        saved.filter { RosterSearch.matches($0.state, query: search) }
    }

    var body: some View {
        List {
            ForEach(shown) { record in
                NavigationLink(value: record) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(record.name).font(.headline)
                        Text(record.summary).font(.subheadline).foregroundStyle(.secondary)
                        if !record.notes.isEmpty {
                            Text(record.notes).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button("Delete", role: .destructive) { context.delete(record) }
                }
                .swipeActions(edge: .leading) {
                    Button("Duplicate") { duplicate(record) }.tint(.indigo)
                }
                .contextMenu {
                    Button { duplicate(record) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                    Button(role: .destructive) { context.delete(record) } label: { Label("Delete", systemImage: "trash") }
                }
            }
        }
        .overlay {
            if saved.isEmpty {
                ContentUnavailableView {
                    Label("No saved characters", systemImage: "person.3")
                } description: {
                    Text("Open a rolled character and choose Save to roster, or enter a share code from a friend.")
                }
            } else if shown.isEmpty {
                ContentUnavailableView.search(text: search)
            }
        }
        .searchable(text: $search, prompt: "Name, race, class or notes")
        .navigationTitle("Roster")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { enteringCode = true } label: { Label("Enter share code", systemImage: "keyboard") }
            }
        }
        .sheet(isPresented: $enteringCode) {
            NavigationStack { EnterCodeScreen(model: model) }
        }
    }

    private func duplicate(_ record: SavedCharacter) {
        context.insert(SavedCharacter(record.state))
    }
}
