import SwiftUI
import RollerKit

/// A problem message with an icon as well as colour, so it doesn't rely on red alone.
struct ProblemText: View {
    let message: String
    var tint: Color = .red

    var body: some View {
        Label {
            Text(message)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
        }
        .foregroundStyle(tint)
    }
}

/// A share code, which VoiceOver reads one character at a time.
struct ShareCodeRow: View {
    let code: String

    var body: some View {
        LabeledContent("Share code") {
            Text(code)
                .font(.footnote.monospaced())
                .speechSpellsOutCharacters()
                .textSelection(.enabled)
        }
        .font(.footnote)
    }
}

/// The two lines used for a character in the party and roster lists, read by VoiceOver
/// as one sentence.
struct CharacterListRow: View {
    let name: String
    let summary: String
    let spokenSummary: String
    var notes: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.headline)
            Text(summary).font(.subheadline).foregroundStyle(.secondary)
            if !notes.isEmpty {
                Text(notes).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(notes.isEmpty ? spokenSummary : "\(spokenSummary). Notes: \(notes)")
    }
}

/// Tells VoiceOver users about a change they can't see, such as a character saved
/// with a swipe.
@MainActor
func announce(_ text: String) {
    AccessibilityNotification.Announcement(text).post()
}
