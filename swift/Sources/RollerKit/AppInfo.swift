import Foundation

/// The About screen's wording, kept here so it is tested without a Mac and the
/// not-affiliated line stays in step with the PDF sheet's footer.
public enum AppInfo {
    public static let name = "Party Roller"

    public static let tagline = "Rolls whole parties of 2nd Edition characters at any level, in one tap."

    /// The plain not-affiliated statement for the About screen and the App Store listing.
    /// The PDF footer uses the short form in `SheetExtras.notAffiliated`.
    public static let notAffiliated =
        "Party Roller is an unofficial fan tool. It is not affiliated with, endorsed, sponsored or "
        + "approved by Wizards of the Coast. Dungeons & Dragons and AD&D are trademarks of "
        + "Wizards of the Coast LLC."

    public static let privacy =
        "Party Roller has no account and collects no data. Everything happens on this iPhone, and "
        + "saved characters stay on it. Nothing leaves the phone unless you share a code or a sheet yourself."

    public static let rulesText =
        "Characters follow the 2nd Edition rules as numbers and tables only. The app holds no rulebook "
        + "text, so keep your own books handy for spell and class descriptions."

    public static let licence = "Free and open source under the MIT licence."

    public static let sourceURL = URL(string: "https://github.com/4161726f6e/DD-2E-Character-Generator")!

    /// "Version 1.0 (3)" from the app's Info.plist values; "Version unknown" if they are missing.
    public static func versionLine(shortVersion: String?, build: String?) -> String {
        guard let shortVersion, !shortVersion.isEmpty else { return "Version unknown" }
        guard let build, !build.isEmpty, build != shortVersion else { return "Version \(shortVersion)" }
        return "Version \(shortVersion) (\(build))"
    }
}
