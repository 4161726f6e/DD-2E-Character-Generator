import SwiftUI
import RollerKit

/// About Party Roller: what it is, the not-affiliated statement, privacy, the rules
/// text note, the licence and the version.
struct AboutScreen: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        return AppInfo.versionLine(shortVersion: info?["CFBundleShortVersionString"] as? String,
                                   build: info?["CFBundleVersion"] as? String)
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(AppInfo.name).font(.title2.bold())
                    Text(AppInfo.tagline).foregroundStyle(.secondary)
                    Text(version).font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }
            Section("Not affiliated") {
                Text(AppInfo.notAffiliated)
            }
            Section("Privacy") {
                Text(AppInfo.privacy)
            }
            Section("Rules") {
                Text(AppInfo.rulesText)
            }
            Section("Licence") {
                Text(AppInfo.licence)
                Link(destination: AppInfo.sourceURL) {
                    Label("Source code on GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                }
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}
