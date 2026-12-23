import Foundation
import SwiftData
import RollerKit

/// A character in the saved roster. It keeps the share code rather than the whole
/// character: the code rebuilds the identical character, and the same code is what a
/// player sends to a friend. Every property has a default so iCloud sync through
/// CloudKit can be added later without a migration.
@Model
final class SavedCharacter {
    var code: String = ""
    var lockKeys: [String] = []
    var notes: String = ""
    var name: String = ""
    var summary: String = ""
    var created: Date = Date()
    var updated: Date = Date()

    init(_ state: SavedCharacterState, now: Date = .now) {
        code = state.code
        lockKeys = state.lockKeys
        notes = state.notes
        name = state.name
        summary = state.summary
        created = now
        updated = now
    }

    var state: SavedCharacterState {
        SavedCharacterState(code: code, lockKeys: lockKeys, notes: notes, name: name, summary: summary)
    }

    /// Takes a re-rolled character or new locks; the notes stay.
    func update(_ state: SavedCharacterState, now: Date = .now) {
        code = state.code
        lockKeys = state.lockKeys
        name = state.name
        summary = state.summary
        updated = now
    }
}
