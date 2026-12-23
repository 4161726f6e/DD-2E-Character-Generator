import Foundation
import RulesEngine

/// What VoiceOver reads for the sheet and the lists. The screens print short forms
/// such as "HP 33 · AC 4", "5′ 7″" and "THAC0"; read aloud those come out as letters
/// and symbols, so these give the words instead.
public enum Spoken {
    /// Spells out the short forms used on the sheet.
    public static func text(_ s: String) -> String {
        var out = s.replacingOccurrences(of: " · ", with: ", ")
        // 5′ 7″ → 5 feet 7 inches
        out = replace(#"(\d+)′ (\d+)″"#, in: out, with: "$1 feet $2 inches")
        // 18/00 or 18/57 → 18, exceptional strength 00
        out = replace(#"^(\d+)/(\d\d)$"#, in: out, with: "$1, exceptional strength $2")
        out = replace(#"(\d+) lb\b"#, in: out, with: "$1 pounds")
        out = replace(#"(\d[\d,]*) XP\b"#, in: out, with: "$1 experience points")
        out = replace(#"×(\d+)"#, in: out, with: "times $1")
        out = replace(#"\bHP per die\b"#, in: out, with: "hit points per die")
        out = replace(#"\bAC\b"#, in: out, with: "armor class")
        out = replace(#"\bHP\b"#, in: out, with: "hit points")
        out = replace(#"\bTHAC0\b"#, in: out, with: "THAC0, to hit armor class 0")
        // Fighter/Mage → Fighter Mage, Find/remove traps → Find or remove traps
        out = replace(#"\bFind/remove\b"#, in: out, with: "Find or remove")
        out = replace(#"([A-Za-z])/([A-Za-z])"#, in: out, with: "$1 $2")
        return out
    }

    /// "Elf Fighter Mage, levels 9 and 10, 33 hit points, armor class 4".
    public static func summary(_ member: PartyMember) -> String {
        let c = member.character
        let levels = c.classLevels.map { String($0.level) }
        let levelText = levels.count == 1 ? "level \(levels[0])" : "levels " + list(levels)
        return "\(text(c.race)) \(text(c.className)), \(levelText), \(c.hitPoints) hit points, armor class \(c.armorClass)"
    }

    /// The same words for a saved character, from the summary stored with it.
    public static func savedSummary(_ summary: String) -> String {
        // "Elf Fighter/Mage 9/10 · HP 33 · AC 4": levels come before the first " · ".
        var parts = summary.components(separatedBy: " · ")
        if let first = parts.first, let space = first.lastIndex(of: " ") {
            let levels = first[first.index(after: space)...].split(separator: "/").map(String.init)
            if !levels.isEmpty, levels.allSatisfy({ Int($0) != nil }) {
                let who = String(first[..<space])
                let levelText = levels.count == 1 ? "level \(levels[0])" : "levels " + list(levels)
                parts[0] = "\(who), \(levelText)"
            }
        }
        let joined = replace(#"\bHP (\d+)"#, in: parts.joined(separator: " · "), with: "$1 hit points")
        return text(joined)
    }

    static func list(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2: return "\(items[0]) and \(items[1])"
        default: return items.dropLast().joined(separator: ", ") + " and " + items.last!
        }
    }

    static func replace(_ pattern: String, in s: String, with template: String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return s }
        return re.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: template)
    }
}

extension SheetRow {
    /// The row's label as VoiceOver reads it.
    public var spokenLabel: String { Spoken.text(label) }

    /// The value and its second line, as VoiceOver reads them.
    public var spokenValue: String {
        let value = Spoken.text(self.value)
        guard let detail, !detail.isEmpty else { return value }
        return "\(value). \(Spoken.text(detail))"
    }
}

extension PartyMember {
    /// What VoiceOver reads for this character in a list.
    public var spokenSummary: String { Spoken.summary(self) }
}
