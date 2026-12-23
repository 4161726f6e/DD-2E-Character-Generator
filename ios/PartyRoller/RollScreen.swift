import SwiftUI
import RollerKit

/// Week 4's roll screen: party size, level, race and class, then the rolled party.
struct RollScreen: View {
    @Bindable var model: PartyModel

    var body: some View {
        Form {
            if let loadError = model.loadError {
                Section { Text(loadError).foregroundStyle(.red) }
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
                        if model.isRolling { Spacer(); ProgressView() }
                    }
                }
                .disabled(model.isRolling || model.roller == nil)
            }
            if let message = model.errorMessage {
                Section { Text(message).foregroundStyle(.red) }
            }
            if !model.party.isEmpty {
                Section {
                    ForEach(model.party) { member in
                        NavigationLink(value: member.id) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(member.character.name).font(.headline)
                                Text(member.summary).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .swipeActions {
                            Button("Re-roll") { model.reroll(member.id) }.tint(.blue)
                        }
                    }
                } header: {
                    Text("Party")
                } footer: {
                    Text("Swipe a character to re-roll it, or open it to lock fields first.")
                }
            }
        }
        .navigationTitle("Party Roller")
    }
}
