import Foundation

/// A page size in PDF points (1/72 inch).
public struct PaperSize: Sendable, Hashable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    public static let letter = PaperSize(width: 612, height: 792)
    public static let a4 = PaperSize(width: 595.28, height: 841.89)

    /// Regions that use US Letter paper; everywhere else uses A4.
    static let letterRegions: Set<String> = ["US", "CA", "MX", "PH", "PR", "CL", "CO", "VE", "GT", "CR", "PA", "SV",
                                             "NI", "DO", "BZ"]

    /// Letter for the United States and the other regions that use it, A4 elsewhere.
    public static func forRegion(_ regionCode: String?) -> PaperSize {
        letterRegions.contains(regionCode?.uppercased() ?? "") ? .letter : .a4
    }
}

/// The two fonts the sheet uses. Both are standard PDF fonts, so nothing is embedded
/// and every PDF reader has them.
public enum PDFFont: String, Sendable, Hashable, CaseIterable {
    case regular = "Helvetica"
    case bold = "Helvetica-Bold"

    /// Width of `text` in points at `size`, as a PDF reader draws it.
    public func width(_ text: String, size: Double) -> Double {
        let table = self == .regular ? FontMetrics.helvetica : FontMetrics.helveticaBold
        let units = WinAnsi.bytes(text).reduce(0) { $0 + Int(table[Int($1) - 32]) }
        return Double(units) * size / 1000
    }
}

/// Text in the PDF's own encoding (Windows-1252, "WinAnsi"), which the standard fonts
/// use. Letters outside it, such as names in other scripts, print as "?".
public enum WinAnsi {
    static let extra: [Unicode.Scalar: UInt8] = [
        "€": 0x80, "‚": 0x82, "ƒ": 0x83, "„": 0x84, "…": 0x85, "†": 0x86, "‡": 0x87, "ˆ": 0x88, "‰": 0x89,
        "Š": 0x8A, "‹": 0x8B, "Œ": 0x8C, "Ž": 0x8E, "‘": 0x91, "’": 0x92, "“": 0x93, "”": 0x94, "•": 0x95,
        "–": 0x96, "—": 0x97, "˜": 0x98, "™": 0x99, "š": 0x9A, "›": 0x9B, "œ": 0x9C, "ž": 0x9E, "Ÿ": 0x9F,
        // Close stand-ins for marks the sheet uses that WinAnsi lacks
        "′": 0x27, "″": 0x22, "−": 0x2D,
    ]

    /// Whether every letter in `text` prints as itself.
    public static func canPrint(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy { s in
            (0x20...0x7E).contains(s.value) || (0xA0...0xFF).contains(s.value) || [0x09, 0x0A, 0x0D].contains(s.value)
                || extra[s] != nil
        }
    }

    public static func bytes(_ text: String) -> [UInt8] {
        var out: [UInt8] = []
        for s in text.unicodeScalars {
            switch s.value {
            case 0x20...0x7E, 0xA0...0xFF: out.append(UInt8(s.value))
            case 0x09, 0x0A, 0x0D: out.append(0x20)
            default: out.append(extra[s] ?? 0x3F)
            }
        }
        return out
    }
}

/// Advance widths of the two standard fonts, from Adobe's published font metrics.
enum FontMetrics {
    /// Helvetica advance widths in 1/1000 em for WinAnsi codes 32 to 255 (0 where WinAnsi has no character).
    static let helvetica: [UInt16] = [
        278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278,
        556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556,
        1015, 667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556, 833, 722, 778,
        667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278, 278, 278, 469, 556,
        333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556, 556,
        556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584, 761,
        556, 0, 222, 556, 333, 1000, 556, 556, 333, 1000, 667, 333, 1000, 0, 611, 0,
        0, 222, 222, 333, 333, 350, 556, 1000, 333, 1000, 500, 333, 944, 0, 500, 667,
        278, 333, 556, 556, 556, 556, 260, 556, 333, 737, 370, 556, 584, 333, 737, 333,
        400, 584, 333, 333, 333, 556, 537, 278, 333, 333, 365, 556, 834, 834, 834, 611,
        667, 667, 667, 667, 667, 667, 1000, 722, 667, 667, 667, 667, 278, 278, 278, 278,
        722, 722, 778, 778, 778, 778, 778, 584, 778, 722, 722, 722, 722, 667, 667, 611,
        556, 556, 556, 556, 556, 556, 889, 500, 556, 556, 556, 556, 278, 278, 278, 278,
        556, 556, 556, 556, 556, 556, 556, 584, 611, 556, 556, 556, 556, 500, 556, 500,
    ]

    /// Helvetica-Bold advance widths in 1/1000 em for WinAnsi codes 32 to 255 (0 where WinAnsi has no character).
    static let helveticaBold: [UInt16] = [
        278, 333, 474, 556, 556, 889, 722, 238, 333, 333, 389, 584, 278, 333, 278, 278,
        556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 333, 333, 584, 584, 584, 611,
        975, 722, 722, 722, 722, 667, 611, 778, 722, 278, 556, 722, 611, 833, 722, 778,
        667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 333, 278, 333, 584, 556,
        333, 556, 611, 556, 611, 556, 333, 611, 611, 278, 278, 556, 278, 889, 611, 611,
        611, 611, 389, 556, 333, 611, 556, 778, 556, 556, 500, 389, 280, 389, 584, 761,
        556, 0, 278, 556, 500, 1000, 556, 556, 333, 1000, 667, 333, 1000, 0, 611, 0,
        0, 278, 278, 500, 500, 350, 556, 1000, 333, 1000, 556, 333, 944, 0, 500, 667,
        278, 333, 556, 556, 556, 556, 280, 556, 333, 737, 370, 556, 584, 333, 737, 333,
        400, 584, 333, 333, 333, 611, 556, 278, 333, 333, 365, 556, 834, 834, 834, 611,
        722, 722, 722, 722, 722, 722, 1000, 722, 667, 667, 667, 667, 278, 278, 278, 278,
        722, 722, 778, 778, 778, 778, 778, 584, 778, 722, 722, 722, 722, 667, 667, 611,
        556, 556, 556, 556, 556, 556, 889, 556, 556, 556, 556, 556, 278, 278, 278, 278,
        611, 611, 611, 611, 611, 611, 611, 584, 611, 611, 611, 611, 611, 556, 611, 556,
    ]
}
