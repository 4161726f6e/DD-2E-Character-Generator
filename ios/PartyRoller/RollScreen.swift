import SwiftUI
import SwiftData
import RollerKit

/// The roll screen: party size, level, race and class, then the rolled party.
struct RollScreen: View {
    @Bindable var model: PartyModel
    @Environment(\.modelContext) private var context
    @State private var savedNames: [String] = []

    var body: some View {
        Form {
            if let loadError = model.loadError {
                Section { ProblemText(message: loadError) }
            }
            Section("Options") {
                Stepper("Characters: \(model.options.count)", value: $model.options.count, in: RollOptions.partySizes)
                Stepper("Level: \(model.options.level)", value: $model.options.level, in: RollOptions.levels)
                Picker("Race", selection: Binding(get: { model.options.race }, set: { model.setRace($0) })) {
                    Text("Any").tag(String?.none)
                    ForEach(model.races, id: \.self) { Text($0).tag(String?.some($0)) }
                }
                Picker("Class", selection: Binding(get: { model.options.className }, set: { model.options.setClass($0) })) {
                    Text("Any").tag(String?.none)
                    ForEach(model.classes, id: \.self) { Text($0).tag(String?.some($0)) }
                }
            }
            Section {
                Button {
                    model.roll()
                } label: {
                    HStack {
                        Text(model.party.isEmpty ? "Roll party" : "Roll a new party")
                        if model.isRolling { Spacer(); ProgressView().accessibilityLabel("Rolling") }
                    }
                }
                .disabled(model.isRolling || model.roller == nil)
            }
            if let message = model.errorMessage {
                Section { ProblemText(message: message) }
            }
            if !model.party.isEmpty {
                Section {
                    ForEach(model.party) { member in
                        NavigationLink(value: member.id) {
                            CharacterListRow(name: member.character.name, summary: member.summary,
                                             spokenSummary: member.spokenSummary)
                        }
                        .swipeActions {
                            Button("Re-roll") { model.reroll(member.id) }.tint(.blue)
                        }
                        .swipeActions(edge: .leading) {
                            Button("Save") { save(member) }.tint(.green)
                        }
                    }
                } header: {
                    Text("Party")
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Swipe left to re-roll a character, right to save it, or open it to lock fields first.")
                        if !savedNames.isEmpty {
                            Text("Saved to the roster: \(savedNames.joined(separator: ", ")).")
                        }
                    }
                }
            }
        }
        .navigationTitle(AppInfo.name)
        .onChange(of: model.party) { old, new in
            savedNames = []
            // A whole new party (not a single re-roll): say so, with a light tap.
            if !new.isEmpty, Set(old.map(\.id)) != Set(new.map(\.id)) {
                announce(new.count == 1 ? "Rolled 1 character." : "Rolled \(new.count) characters.")
            }
        }
        .sensoryFeedback(.success, trigger: model.party.map(\.id))
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink(value: AppRoute.about) {
                    Label("About", systemImage: "info.circle")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                NavigationLink(value: AppRoute.roster) {
                    Label("Roster", systemImage: "person.3")
                }
            }
        }
    }

    private func save(_ member: PartyMember) {
        guard let state = model.savedState(member) else { return }
        context.insert(SavedCharacter(state))
        savedNames.append(member.character.name)
        announce("Saved \(member.character.name) to the roster.")
    }
}
