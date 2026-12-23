import Testing
import RulesEngine

/// Every character in tests/corpus/characters.json must come out exactly the same as
/// the Python engine wrote it. This is the same check as tests/test_corpus.py.
@Suite struct CorpusTests {
    @Test func corpusSchemaMatchesEngine() {
        #expect(Fixtures.corpus.schema == RulesEngine.schemaVersion)
        #expect(Fixtures.corpus.entries.count >= 90)
    }

    @Test(arguments: Fixtures.corpus.entries)
    func corpusCharacter(_ entry: Fixtures.CorpusEntry) throws {
        let got = try Fixtures.json(try Fixtures.engine.generateCharacter(entry.request))
        let differences = got.differences(from: entry.expected)
        #expect(differences.isEmpty, "\(differences.prefix(10).joined(separator: "\n"))")
    }
}
