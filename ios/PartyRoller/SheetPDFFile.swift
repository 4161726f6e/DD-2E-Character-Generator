import CoreTransferable
import Foundation
import RollerKit
import UniformTypeIdentifiers

/// The PDF character sheet, made only when the player picks where to send it.
struct SheetPDFFile: Transferable, Sendable {
    let member: PartyMember
    let extras: SheetExtras
    let paper: PaperSize

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .pdf) { file in
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Sheets", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(SheetPDF.fileName(file.member.character, shareCode: file.extras.shareCode))
            try SheetPDF.data(file.member.character, extras: file.extras, paper: file.paper).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
