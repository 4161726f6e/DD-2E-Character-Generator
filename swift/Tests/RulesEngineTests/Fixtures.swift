import Foundation
import RulesEngine
import Testing

/// The repository's own rules/ folder and corpus, found from this file's path.
enum Fixtures {
    static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()   // RulesEngineTests
        .deletingLastPathComponent()   // Tests
        .deletingLastPathComponent()   // swift
        .deletingLastPathComponent()   // repository root

    static let rules: RulesData = {
        do { return try RulesData(rulesDirectory: repoRoot.appendingPathComponent("rules")) }
        catch { fatalError("Could not load rules: \(error)") }
    }()

    static let engine = RulesEngine(rules: rules)

    struct CorpusEntry: Sendable, CustomTestStringConvertible {
        let request: CharacterRequest
        let expected: JSONValue
        var testDescription: String {
            "\(request.seed)-L\(request.level)-\(request.race ?? "None")-\(request.className ?? "None")"
        }
    }

    static let corpus: (schema: Int, entries: [CorpusEntry]) = {
        do {
            let data = try Data(contentsOf: repoRoot.appendingPathComponent("tests/corpus/characters.json"))
            guard case .object(let file) = try JSONDecoder().decode(JSONValue.self, from: data),
                  let schema = file["schema"]?.intValue,
                  case .array(let characters)? = file["characters"] else { fatalError("Corpus has an unexpected shape") }
            let entries = characters.map { item -> CorpusEntry in
                guard case .object(let e) = item, case .object(let input)? = e["input"], let expected = e["expected"],
                      let seed = input["seed"]?.intValue, let level = input["level"]?.intValue else {
                    fatalError("Corpus entry has an unexpected shape")
                }
                return CorpusEntry(request: CharacterRequest(seed: UInt64(seed), level: level,
                                                             race: input["race"]?.stringValue,
                                                             className: input["class"]?.stringValue),
                                   expected: expected)
            }
            return (schema, entries)
        } catch {
            fatalError("Could not load corpus: \(error)")
        }
    }()

    /// A character as the same JSON the Python engine writes.
    static func json(_ character: Character) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: try JSONEncoder().encode(character))
    }
}
