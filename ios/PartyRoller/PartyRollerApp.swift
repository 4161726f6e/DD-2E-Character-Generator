import SwiftUI
import SwiftData
import UIKit
import RollerKit
import RulesEngine

/// Party Roller (working name): rolls whole AD&D 2nd Edition parties at any level,
/// offline and with no account. Saved characters stay on the phone (SwiftData). The
/// rules come from the repository's rules/ folder, copied into the app bundle at build time.
///
/// Launched with `-ScreenshotScreen roll|detail|roster|about`, it shows a fixed party
/// and roster kept in memory, for App Store screenshots and the simulator check in CI
/// (ios/scripts/screenshots.sh). The player's saved roster is never opened in that mode.
@main
struct PartyRollerApp: App {
    @State private var model = PartyModel.load()
    private let screenshot: ScreenshotDemo.Screen?
    private let container: ModelContainer

    init() {
        let screen = ScreenshotDemo.screen(arguments: ProcessInfo.processInfo.arguments)
        screenshot = screen
        do {
            container = try ModelContainer(for: SavedCharacter.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: screen != nil))
        } catch {
            fatalError("The saved roster could not be opened: \(error)")
        }
        if screen != nil { UIView.setAnimationsEnabled(false) }
    }

    var body: some Scene {
        WindowGroup {
            RootView(model: model, screenshot: screenshot)
        }
        .modelContainer(container)
    }
}

/// Screens reached from the roll screen's toolbar.
enum AppRoute: Hashable {
    case roster, about
}

struct RootView: View {
    let model: PartyModel
    let screenshot: ScreenshotDemo.Screen?
    @Environment(\.modelContext) private var context
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            RollScreen(model: model)
                .navigationDestination(for: UUID.self) { id in
                    CharacterDetailScreen(model: model, memberID: id)
                }
                .navigationDestination(for: SavedCharacter.self) { record in
                    SavedCharacterScreen(model: model, record: record)
                }
                .navigationDestination(for: AppRoute.self) { route in
                    switch route {
                    case .roster: RosterScreen(model: model)
                    case .about: AboutScreen()
                    }
                }
        }
        .task { if let screenshot { showScreenshot(screenshot) } }
    }

    /// Sets up the fixed party and roster, opens the screen, and leaves a note in the
    /// app's Documents folder so the screenshot script knows the app got this far.
    private func showScreenshot(_ screen: ScreenshotDemo.Screen) {
        var status = "ok \(screen.rawValue)"
        do {
            guard let roller = model.roller else { throw RulesError.badData(model.loadError ?? "no rules") }
            let party = try ScreenshotDemo.party(roller)
            model.showScreenshotParty(party)
            for state in try ScreenshotDemo.roster(roller) { context.insert(SavedCharacter(state)) }
            switch screen {
            case .roll: break
            case .detail: path.append(party[0].id)
            case .roster: path.append(AppRoute.roster)
            case .about: path.append(AppRoute.about)
            }
        } catch {
            status = "error \(error)"
        }
        if let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            try? status.write(to: docs.appendingPathComponent("screenshot-ready.txt"), atomically: true, encoding: .utf8)
        }
    }
}
