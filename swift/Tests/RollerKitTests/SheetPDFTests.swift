import Foundation
import Testing
import RulesEngine
@testable import RollerKit

@Suite struct SheetPDFTests {
    let engine = Fixtures.roller.engine

    /// Characters with the longest sheets: triple classes, priests with many spheres, thieves.
    static let requests = [
        CharacterRequest(seed: 31337, level: 20, className: "Fighter/Mage/Druid"),
        CharacterRequest(seed: 4242, level: 10, race: "Elf", className: "Fighter/Mage"),
        CharacterRequest(seed: 77, level: 7, race: "Half-Elf", className: "Fighter/Mage/Cleric"),
        CharacterRequest(seed: 5, level: 20, className: "Priest"),
        CharacterRequest(seed: 6, level: 20, className: "Bard"),
        CharacterRequest(seed: 7, level: 20, race: "Halfling", className: "Fighter/Thief"),
        CharacterRequest(seed: 8, level: 1, className: "Fighter"),
    ]

    var characters: [Character] { get throws { try Self.requests.map { try engine.generateCharacter($0) } } }

    static let longNotes = (1...60).map { "Session \($0): the party met a merchant (again) and bought rope, lanterns, and a very suspicious map of the Underdark." }
        .joined(separator: "\n")

    struct Box { let x0, x1, y0, y1: Double; let text: String }

    func textBoxes(_ page: PDFPage) -> [Box] {
        page.drawings.compactMap {
            guard case let .text(t, x, y, size, font, _) = $0, !t.isEmpty else { return nil }
            return Box(x0: x, x1: x + font.width(t, size: size), y0: y - 0.21 * size, y1: y + 0.72 * size, text: t)
        }
    }

    @Test(arguments: [PaperSize.letter, PaperSize.a4])
    func everythingStaysOnThePageWithoutOverlapping(paper: PaperSize) throws {
        for c in try characters {
            for notes in ["", Self.longNotes] {
                let pages = SheetPDF.layout(CharacterSheet(c), seed: c.seed,
                                            extras: SheetExtras(shareCode: "2E-04CV-8TMJ-45GM-HB4S-M8", notes: notes), paper: paper)
                for page in pages {
                    let boxes = textBoxes(page)
                    for b in boxes {
                        #expect(b.x0 >= SheetPDF.margin - 0.01 && b.x1 <= paper.width - SheetPDF.margin + 0.01, "\(b.text)")
                        #expect(b.y0 >= 18 && b.y1 <= paper.height - SheetPDF.margin + 0.01, "\(b.text)")
                    }
                    for (i, a) in boxes.enumerated() {
                        for b in boxes[(i + 1)...] {
                            let overlap = a.x0 < b.x1 - 0.01 && b.x0 < a.x1 - 0.01 && a.y0 < b.y1 - 0.01 && b.y0 < a.y1 - 0.01
                            #expect(!overlap, "\(c.name): '\(a.text)' overlaps '\(b.text)'")
                        }
                    }
                }
            }
        }
    }

    @Test func shortSheetsFitOnOnePage() throws {
        for c in try characters {
            #expect(SheetPDF.layout(CharacterSheet(c), seed: c.seed, extras: SheetExtras(), paper: .letter).count == 1,
                    "\(c.className) level \(c.classLevels.map(\.level))")
        }
    }

    @Test func everyRowAndNoteIsOnTheSheet() throws {
        for c in try characters {
            let sheet = CharacterSheet(c)
            let pages = SheetPDF.layout(sheet, seed: c.seed, extras: SheetExtras(notes: Self.longNotes), paper: .a4)
            #expect(pages.count >= 2)
            let texts = pages.flatMap(textBoxes).map(\.text)
            let all = texts.joined(separator: " ").split(separator: " ").joined(separator: " ")
            for section in sheet.sections {
                #expect(texts.contains(section.title))
                for row in section.rows {
                    #expect(texts.contains(row.label), "\(row.label)")
                    let value = row.value.split(separator: " ").joined(separator: " ")
                    #expect(all.contains(value), "\(row.label): \(row.value)")
                    if let detail = row.detail { #expect(all.contains(detail.split(separator: " ").joined(separator: " "))) }
                }
            }
            #expect(all.contains("Session 60: the party met a merchant"))
            #expect(texts.contains("Page 1 of \(pages.count)") && texts.contains("Page \(pages.count) of \(pages.count)"))
            #expect(texts.contains { $0.contains(SheetExtras.notAffiliated) })
        }
    }

    @Test func emptyNotesGiveLinesToWriteOn() throws {
        let c = try characters[6]
        let pages = SheetPDF.layout(CharacterSheet(c), seed: c.seed, extras: SheetExtras(), paper: .letter)
        let lines = pages[0].drawings.filter { if case .line(_, _, _, _, let w, let g) = $0 { return w == 0.5 && g == 0.75 }; return false }
        #expect(lines.count == SheetPDF.blankNoteLines)
    }

    @Test func pdfFileIsWellFormed() throws {
        let c = try characters[0]
        let data = SheetPDF.data(c, extras: SheetExtras(shareCode: "2E-TEST", notes: Self.longNotes), paper: .letter)
        let bytes = [UInt8](data)
        let text = String(decoding: bytes, as: UTF8.self)
        #expect(text.hasPrefix("%PDF-1.4\n"))
        #expect(text.hasSuffix("%%EOF\n"))
        // startxref points at the xref table, and every xref offset at its object
        func lastOffset(_ pattern: String) -> Int? {
            let p = Array(pattern.utf8)
            return stride(from: bytes.count - p.count, through: 0, by: -1).first { Array(bytes[$0..<($0 + p.count)]) == p }
        }
        guard let xref = lastOffset("\nxref\n"), let start = lastOffset("startxref\n") else {
            Issue.record("No xref")
            return
        }
        let tail = String(decoding: bytes[(start + 10)...], as: UTF8.self)
        #expect(Int(tail.prefix { $0.isNumber }) == xref + 1)
        let table = String(decoding: bytes[(xref + 6)..<start], as: UTF8.self)
        let entries = table.split(separator: "\n").dropFirst(2).filter { $0.hasSuffix(" n ") }
        #expect(entries.count >= 7)
        for (n, entry) in entries.enumerated() {
            let offset = Int(entry.prefix(10))!
            let expected = Array("\(n + 1) 0 obj".utf8)
            #expect(Array(bytes[offset..<(offset + expected.count)]) == expected, "object \(n + 1)")
        }
        var streams = 0
        var from = 0
        while let r = (from..<bytes.count).first(where: { bytes[$0...].starts(with: Array("/Length ".utf8)) }) {
            let digits = bytes[(r + 8)...].prefix { (0x30...0x39).contains($0) }
            let length = Int(String(decoding: digits, as: UTF8.self))!
            let begin = r + 8 + digits.count + Array(" >>\nstream\n".utf8).count
            #expect(Array(bytes[(begin + length)..<(begin + length + 10)]) == Array("\nendstream".utf8))
            streams += 1
            from = begin + length
        }
        #expect(streams == 2)   // two pages
        #expect(text.contains("/Count 2"))
        #expect(bytes.dropFirst(15).allSatisfy { $0 < 128 })   // plain ASCII after the binary marker line
    }

    @Test func textIsEncodedForThePDF() {
        #expect(PDFWriter.literal("Ann (the) \\ bold") == Array("(Ann \\(the\\) \\\\ bold)".utf8))
        #expect(PDFWriter.literal("Zoë ×3") == Array("(Zo\\353 \\3273)".utf8))
        #expect(WinAnsi.bytes("5′ 6″") == Array("5' 6\"".utf8))
        #expect(WinAnsi.bytes("佐藤") == [0x3F, 0x3F])
        #expect(WinAnsi.canPrint("Zoë · Ötzi – 5′") && !WinAnsi.canPrint("佐藤"))
        #expect(PDFWriter.number(12) == "12" && PDFWriter.number(12.5) == "12.5" && PDFWriter.number(0.333) == "0.33")
    }

    @Test func wrappingAndFitting() {
        let lines = SheetPDF.wrap("Paralyzation poison death and a supercalifragilisticexpialidociouslylongword", width: 60, size: 9, font: .regular)
        #expect(lines.allSatisfy { PDFFont.regular.width($0, size: 9) <= 60 })
        #expect(lines.joined().replacingOccurrences(of: " ", with: "") == "Paralyzationpoisondeathandasupercalifragilisticexpialidociouslylongword")
        let fitted = SheetPDF.fit(String(repeating: "Bartholomew ", count: 10), width: 100, size: 20, font: .bold)
        #expect(fitted.hasSuffix("…") && PDFFont.bold.width(fitted, size: 20) <= 100)
        // Helvetica widths from the published metrics
        #expect(PDFFont.regular.width("A", size: 1000) == 667 && PDFFont.bold.width("W", size: 1000) == 944)
    }

    @Test func fileNamesDontCollide() throws {
        let c = try characters[1]
        let a = SheetPDF.fileName(c, shareCode: "2E-04CV-8TMJ-45GM-HB4S-M8")
        let b = SheetPDF.fileName(c, shareCode: "2E-04CV-8ZZZ-45GM-HB4S-M8")
        #expect(a != b && a.hasSuffix(".pdf") && a.hasPrefix(c.name))
        #expect(!SheetPDF.fileName(c, shareCode: nil).contains("/"))
    }

    @Test func paperFollowsTheRegion() {
        #expect(PaperSize.forRegion("US") == .letter && PaperSize.forRegion("ca") == .letter)
        #expect(PaperSize.forRegion("GB") == .a4 && PaperSize.forRegion(nil) == .a4)
    }

    /// Writes sample sheets for a person to look at when SHEET_PDF_OUT names a folder.
    @Test func writeSamplesWhenAsked() throws {
        guard let dir = ProcessInfo.processInfo.environment["SHEET_PDF_OUT"] else { return }
        for (i, c) in try characters.enumerated() {
            let code = try ShareCode.encode(Self.requests[i], rules: Fixtures.rules)
            let notes = i == 0 ? Self.longNotes : (i == 1 ? "Met the party in Waterdeep.\nOwes the guild 40 gp." : "")
            let data = SheetPDF.data(c, extras: SheetExtras(shareCode: code, notes: notes), paper: i % 2 == 0 ? .letter : .a4)
            try data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("sample-\(i)-\(SheetPDF.fileName(c, shareCode: code))"))
        }
    }
}
