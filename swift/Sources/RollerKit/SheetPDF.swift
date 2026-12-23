import Foundation
import RulesEngine

/// One thing drawn on a PDF page. Coordinates are PDF points from the bottom-left
/// corner; `y` of a text is its baseline. `gray` is 0 for black, 1 for white.
public enum PDFDrawing: Hashable, Sendable {
    case text(String, x: Double, y: Double, size: Double, font: PDFFont, gray: Double)
    case line(x1: Double, y1: Double, x2: Double, y2: Double, width: Double, gray: Double)
}

public struct PDFPage: Hashable, Sendable {
    public var drawings: [PDFDrawing] = []
}

/// What goes on the sheet besides the character itself.
public struct SheetExtras: Sendable, Hashable {
    public var shareCode: String?
    public var notes: String
    /// Shown in the footer, such as "Party Roller".
    public var appName: String

    public static let notAffiliated = "Not affiliated with or endorsed by Wizards of the Coast."

    public init(shareCode: String? = nil, notes: String = "", appName: String = "Party Roller") {
        self.shareCode = shareCode
        self.notes = notes
        self.appName = appName
    }
}

/// The printable character sheet: the same sections as the detail screen, in two
/// columns, with the share code at the top and the player's notes (or lines to write
/// on) at the end. Layout and PDF bytes are made here, in plain Swift, so they are
/// tested on any platform; the app only saves the bytes and opens the share sheet.
public enum SheetPDF {
    static let margin = 36.0
    static let columnGap = 18.0
    static let sectionGap = 10.0
    static let blankNoteLines = 10

    /// The sheet as a PDF file.
    public static func data(_ character: Character, extras: SheetExtras, paper: PaperSize) -> Data {
        let sheet = CharacterSheet(character)
        return PDFWriter.document(pages: layout(sheet, seed: character.seed, extras: extras, paper: paper),
                                  paper: paper, title: sheet.title, producer: extras.appName)
    }

    /// A file name for the sheet that two characters with the same name don't share,
    /// such as "Wren 2E-04CV-8TMJ.pdf".
    public static func fileName(_ character: Character, shareCode: String?) -> String {
        let allowed = character.name.unicodeScalars.map { s -> Swift.Character in
            CharacterSet.alphanumerics.contains(s) || s == " " || s == "-" ? Swift.Character(s) : "_"
        }
        var stem = String(allowed).trimmingCharacters(in: .whitespaces)
        if stem.isEmpty { stem = "Character" }
        let tag = shareCode.map { String($0.prefix(12)) } ?? "seed \(character.seed)"
        return "\(stem) \(tag).pdf"
    }

    // MARK: Layout

    /// A piece of a column that is never split: a section heading, a row, a line of notes.
    struct Block {
        var height: Double
        /// Draws the block with its top-left corner at (x, top), `width` wide.
        var draw: (_ x: Double, _ top: Double, _ width: Double) -> [PDFDrawing]
        /// A heading stays with the block after it.
        var keepWithNext = false
        /// On a heading: the height of its whole section, kept in one column when short.
        var sectionHeight = 0.0
    }

    public static func layout(_ sheet: CharacterSheet, seed: UInt64, extras: SheetExtras, paper: PaperSize) -> [PDFPage] {
        let contentWidth = paper.width - 2 * margin
        let columnWidth = (contentWidth - columnGap) / 2
        var blocks: [Block] = []
        for section in sheet.sections {
            blocks += sectionBlocks(section, width: columnWidth)
        }
        blocks += noteBlocks(extras.notes, width: columnWidth)
        // Each heading learns its section's height
        var h = blocks.count - 1
        var running = 0.0
        while h >= 0 {
            running += blocks[h].height
            if blocks[h].keepWithNext {
                blocks[h].sectionHeight = running
                running = 0
            }
            h -= 1
        }

        var pages: [PDFPage] = []
        var page = PDFPage()
        page.drawings += firstHeader(sheet, seed: seed, extras: extras, paper: paper)
        var top = paper.height - margin - 58
        var bodyTop = top
        let bottom = margin + 4
        var column = 0
        func columnX() -> Double { margin + Double(column) * (columnWidth + columnGap) }
        func nextColumn() {
            if column == 0 {
                column = 1
            } else {
                pages.append(page)
                page = PDFPage()
                page.drawings += laterHeader(sheet, paper: paper)
                bodyTop = paper.height - margin - 30
                column = 0
            }
            top = bodyTop
        }
        var i = 0
        while i < blocks.count {
            let block = blocks[i]
            var needed = block.height
            if block.keepWithNext, i + 1 < blocks.count { needed += blocks[i + 1].height }
            // A short section moves to the next column whole rather than split
            if block.keepWithNext && block.sectionHeight <= 0.4 * (bodyTop - bottom) { needed = max(needed, block.sectionHeight) }
            let atColumnTop = top == bodyTop
            if top - needed < bottom && !atColumnTop {
                nextColumn()
                continue
            }
            page.drawings += block.draw(columnX(), top, columnWidth)
            top -= block.height
            if i + 1 < blocks.count, blocks[i + 1].keepWithNext { top -= sectionGap }
            i += 1
        }
        pages.append(page)

        for (n, _) in pages.enumerated() {
            pages[n].drawings += footer(page: n + 1, of: pages.count, extras: extras, paper: paper)
        }
        return pages
    }

    static func firstHeader(_ sheet: CharacterSheet, seed: UInt64, extras: SheetExtras, paper: PaperSize) -> [PDFDrawing] {
        let top = paper.height - margin
        let right = paper.width - margin
        var d: [PDFDrawing] = []
        var codeWidth = 0.0
        if let code = extras.shareCode {
            codeWidth = max(PDFFont.bold.width(code, size: 10), PDFFont.regular.width("SHARE CODE", size: 7))
            d.append(rightText("SHARE CODE", right: right, y: top - 8, size: 7, font: .regular, gray: 0.45))
            d.append(rightText(code, right: right, y: top - 21, size: 10, font: .bold, gray: 0))
        }
        let seedText = "Seed \(seed)"
        codeWidth = max(codeWidth, PDFFont.regular.width(seedText, size: 7))
        d.append(rightText(seedText, right: right, y: top - 33, size: 7, font: .regular, gray: 0.45))
        let nameWidth = paper.width - 2 * margin - codeWidth - 16
        d.append(.text(fit(sheet.title, width: nameWidth, size: 20, font: .bold), x: margin, y: top - 20, size: 20,
                       font: .bold, gray: 0))
        d.append(.text(fit(sheet.subtitle, width: nameWidth, size: 11, font: .regular), x: margin, y: top - 37, size: 11,
                       font: .regular, gray: 0.35))
        d.append(.line(x1: margin, y1: top - 46, x2: right, y2: top - 46, width: 1, gray: 0))
        return d
    }

    static func laterHeader(_ sheet: CharacterSheet, paper: PaperSize) -> [PDFDrawing] {
        let top = paper.height - margin
        let text = fit(sheet.title + " (continued)", width: paper.width - 2 * margin, size: 12, font: .bold)
        return [
            .text(text, x: margin, y: top - 12, size: 12, font: .bold, gray: 0),
            .line(x1: margin, y1: top - 20, x2: paper.width - margin, y2: top - 20, width: 0.75, gray: 0),
        ]
    }

    static func footer(page: Int, of count: Int, extras: SheetExtras, paper: PaperSize) -> [PDFDrawing] {
        let y = margin - 14
        let pageText = "Page \(page) of \(count)"
        let left = fit("\(extras.appName) · \(SheetExtras.notAffiliated)",
                       width: paper.width - 2 * margin - PDFFont.regular.width(pageText, size: 7) - 12, size: 7, font: .regular)
        return [
            .text(left, x: margin, y: y, size: 7, font: .regular, gray: 0.45),
            rightText(pageText, right: paper.width - margin, y: y, size: 7, font: .regular, gray: 0.45),
        ]
    }

    static func sectionBlocks(_ section: SheetSection, width: Double) -> [Block] {
        var blocks = [heading(section.title)]
        for row in section.rows { blocks.append(rowBlock(row, width: width)) }
        if let footer = section.footer {
            for line in wrap(footer, width: width, size: 7, font: .regular) {
                blocks.append(Block(height: 9) { x, top, _ in
                    [.text(line, x: x, y: top - 7, size: 7, font: .regular, gray: 0.45)]
                })
            }
        }
        return blocks
    }

    static func heading(_ title: String) -> Block {
        Block(height: 17, draw: { x, top, width in
            [.text(fit(title, width: width, size: 10, font: .bold), x: x, y: top - 11, size: 10, font: .bold, gray: 0),
             .line(x1: x, y1: top - 14.5, x2: x + width, y2: top - 14.5, width: 0.5, gray: 0.6)]
        }, keepWithNext: true)
    }

    /// A row: the label on the left and the value on the right when both fit on one
    /// line, otherwise the value wrapped under the label; then any detail, wrapped.
    static func rowBlock(_ row: SheetRow, width: Double) -> Block {
        let labelWidth = PDFFont.regular.width(row.label, size: 8)
        let valueWidth = PDFFont.bold.width(row.value, size: 9)
        let oneLine = labelWidth + 8 + valueWidth <= width
        let valueLines = oneLine ? [] : wrap(row.value, width: width, size: 9, font: .bold)
        let detailLines = row.detail.map { wrap($0, width: width, size: 7, font: .regular) } ?? []
        let height = 12 + Double(valueLines.count) * 11 + Double(detailLines.count) * 9 + 3
        return Block(height: height) { x, top, width in
            var d: [PDFDrawing] = [.text(fit(row.label, width: width, size: 8, font: .regular), x: x, y: top - 9,
                                         size: 8, font: .regular, gray: 0.4)]
            var y = top - 9
            if oneLine {
                d.append(rightText(row.value, right: x + width, y: y, size: 9, font: .bold, gray: 0))
            } else {
                for line in valueLines {
                    y -= 11
                    d.append(.text(line, x: x, y: y, size: 9, font: .bold, gray: 0))
                }
            }
            y -= 1
            for line in detailLines {
                y -= 9
                d.append(.text(line, x: x, y: y, size: 7, font: .regular, gray: 0.45))
            }
            return d
        }
    }

    /// The player's notes, wrapped, or ruled lines to write on when there are none.
    static func noteBlocks(_ notes: String, width: Double) -> [Block] {
        var blocks = [heading("Notes")]
        let paragraphs = notes.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        if paragraphs.allSatisfy(\.isEmpty) {
            for _ in 0..<blankNoteLines {
                blocks.append(Block(height: 18) { x, top, width in
                    [.line(x1: x, y1: top - 16, x2: x + width, y2: top - 16, width: 0.5, gray: 0.75)]
                })
            }
            return blocks
        }
        for paragraph in paragraphs {
            let lines = paragraph.isEmpty ? [""] : wrap(paragraph, width: width, size: 9, font: .regular)
            for line in lines {
                blocks.append(Block(height: 12) { x, top, _ in
                    line.isEmpty ? [] : [.text(line, x: x, y: top - 9, size: 9, font: .regular, gray: 0)]
                })
            }
        }
        return blocks
    }

    // MARK: Text helpers

    static func rightText(_ text: String, right: Double, y: Double, size: Double, font: PDFFont, gray: Double) -> PDFDrawing {
        .text(text, x: right - font.width(text, size: size), y: y, size: size, font: font, gray: gray)
    }

    /// Word-wraps `text` to `width`; a word wider than the line is broken.
    public static func wrap(_ text: String, width: Double, size: Double, font: PDFFont) -> [String] {
        var lines: [String] = []
        var line = ""
        for word in text.split(separator: " ", omittingEmptySubsequences: true).map(String.init) {
            let candidate = line.isEmpty ? word : line + " " + word
            if font.width(candidate, size: size) <= width {
                line = candidate
                continue
            }
            if !line.isEmpty { lines.append(line) }
            var rest = word
            while font.width(rest, size: size) > width {
                var cut = ""
                for ch in rest {
                    if font.width(cut + String(ch), size: size) > width { break }
                    cut.append(ch)
                }
                if cut.isEmpty { cut = String(rest.prefix(1)) }
                lines.append(cut)
                rest = String(rest.dropFirst(cut.count))
            }
            line = rest
        }
        if !line.isEmpty { lines.append(line) }
        return lines
    }

    /// `text`, cut short with "…" if it is wider than `width`.
    public static func fit(_ text: String, width: Double, size: Double, font: PDFFont) -> String {
        if font.width(text, size: size) <= width { return text }
        var cut = text
        while !cut.isEmpty && font.width(cut + "…", size: size) > width { cut.removeLast() }
        return cut.trimmingCharacters(in: .whitespaces) + "…"
    }
}

/// Writes PDF 1.4 files with the two standard Helvetica fonts. Small on purpose: text
/// and lines are all the sheet draws.
public enum PDFWriter {
    public static func document(pages: [PDFPage], paper: PaperSize, title: String, producer: String) -> Data {
        var out: [UInt8] = Array("%PDF-1.4\n%\u{E2}\u{E3}\u{CF}\u{D3}\n".unicodeScalars.map { UInt8($0.value) })
        var offsets: [Int] = []
        func object(_ body: [UInt8]) {
            offsets.append(out.count)
            out += Array("\(offsets.count) 0 obj\n".utf8) + body + Array("\nendobj\n".utf8)
        }
        let firstPage = 6
        let kids = (0..<pages.count).map { "\(firstPage + 2 * $0) 0 R" }.joined(separator: " ")
        object(Array("<< /Type /Catalog /Pages 2 0 R >>".utf8))
        object(Array("<< /Type /Pages /Kids [\(kids)] /Count \(pages.count) >>".utf8))
        for font in PDFFont.allCases {
            object(Array("<< /Type /Font /Subtype /Type1 /BaseFont /\(font.rawValue) /Encoding /WinAnsiEncoding >>".utf8))
        }
        object(Array("<< /Title ".utf8) + literal(title) + Array(" /Producer ".utf8) + literal(producer) + Array(" >>".utf8))
        let box = "[0 0 \(number(paper.width)) \(number(paper.height))]"
        for (n, page) in pages.enumerated() {
            let content = stream(page)
            object(Array("<< /Type /Page /Parent 2 0 R /MediaBox \(box) /Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents \(firstPage + 2 * n + 1) 0 R >>".utf8))
            object(Array("<< /Length \(content.count) >>\nstream\n".utf8) + content + Array("\nendstream".utf8))
        }
        let xref = out.count
        var tail = "xref\n0 \(offsets.count + 1)\n0000000000 65535 f \n"
        for o in offsets { tail += String(repeating: "0", count: 10 - String(o).count) + "\(o) 00000 n \n" }
        tail += "trailer\n<< /Size \(offsets.count + 1) /Root 1 0 R /Info 5 0 R >>\nstartxref\n\(xref)\n%%EOF\n"
        out += Array(tail.utf8)
        return Data(out)
    }

    static func stream(_ page: PDFPage) -> [UInt8] {
        var s: [UInt8] = []
        for d in page.drawings {
            switch d {
            case let .text(text, x, y, size, font, gray):
                let f = font == .regular ? "F1" : "F2"
                s += Array("BT /\(f) \(number(size)) Tf \(number(gray)) g 1 0 0 1 \(number(x)) \(number(y)) Tm ".utf8)
                s += literal(text) + Array(" Tj ET\n".utf8)
            case let .line(x1, y1, x2, y2, width, gray):
                s += Array("\(number(gray)) G \(number(width)) w \(number(x1)) \(number(y1)) m \(number(x2)) \(number(y2)) l S\n".utf8)
            }
        }
        return s
    }

    /// A PDF string in WinAnsi, with ( ) \ escaped and bytes above 126 written in octal
    /// so the file stays plain ASCII.
    static func literal(_ text: String) -> [UInt8] {
        var s: [UInt8] = [0x28]
        for b in WinAnsi.bytes(text) {
            switch b {
            case 0x28, 0x29, 0x5C: s += [0x5C, b]
            case 0x20...0x7E: s.append(b)
            default: s += Array(("\\" + String(b, radix: 8)).utf8)
            }
        }
        s.append(0x29)
        return s
    }

    /// A number with at most two decimals and no trailing zeros, as PDF content expects.
    static func number(_ v: Double) -> String {
        let r = (v * 100).rounded() / 100
        if r == r.rounded() { return String(Int(r)) }
        var t = String(format: "%.2f", r)
        while t.hasSuffix("0") { t.removeLast() }
        return t
    }
}
