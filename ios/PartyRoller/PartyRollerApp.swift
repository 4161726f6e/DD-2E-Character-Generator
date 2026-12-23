import SwiftUI
import SwiftData

/// Party Roller (working name): rolls whole AD&D 2nd Edition parties at any level,
/// offline and with no account. Saved characters stay on the phone (SwiftData). The
/// rules come from the repository's rules/ folder, copied into the app bundle at build time.
@main
struct PartyRollerApp: App {
    @State private var model = PartyModel.load()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                RollScreen(model: model)
                    .navigationDestination(for: UUID.self) { id in
                        CharacterDetailScreen(model: model, memberID: id)
                    }
                    .navigationDestination(for: SavedCharacter.self) { record in
                        SavedCharacterScreen(model: model, record: record)
                    }
            }
        }
        .modelContainer(for: SavedCharacter.self)
    }
}
