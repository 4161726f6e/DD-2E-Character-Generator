import Foundation
@testable import RulesEngine
import Testing

/// tests/corpus/share_codes.json, written by tests/make_share_codes.py. Python's
/// tests/test_share_codes.py checks the same file, so both engines agree on every code.
enum ShareVectors {
    struct Request: Decodable, Sendable {
        let seed: UInt64
        let level: Int
        let race: String?
        let `class`: String?
        let locks: Locks?

        struct Locks: Decodable, Sendable {
            let abilities: [String: Int]?
            let gender: String?
            let name: String?
        }

        var characterRequest: CharacterRequest {
            var l = CharacterLocks(gender: locks?.gender, name: locks?.name)
            for (k, v) in locks?.abilities ?? [:] { l.abilities[Ability(rawValue: k)!] = v }
            return CharacterRequest(seed: seed, level: level, race: race, className: `class`, locks: l)
        }
    }

    /// The fields a rebuilt character is compared on.
    struct Summary: Codable, Equatable, Sendable {
        let seed: UInt64
        let name, gender, race, `class`, alignment: String
        let levels, abilities, rolled_abilities: [String: Int]
        let exceptional_strength, hit_points, armor_class, thac0: Int
    }

    struct Valid: Decodable, Sendable, CustomTestStringConvertible {
        let request: Request
        let code: String
        let character: Summary
        var testDescription: String { code }
    }

    struct Invalid: Decodable, Sendable, CustomTestStringConvertible {
        let code: String
        let error: String
        var testDescription: String { "\(error): \(code)" }
    }

    struct Pasted: Decodable, Sendable {
        let text: String
        let code: String
    }

    struct OtherRules: Decodable, Sendable {
        let code: String
        let request: Request
    }

    struct File: Decodable, Sendable {
        let format_version: Int
        let rules_fingerprint: Int
        let valid: [Valid]
        let invalid: [Invalid]
        let pasted: [Pasted]
        let other_rules: OtherRules
    }

    static let file: File = {
        do {
            let data = try Data(contentsOf: Fixtures.repoRoot.appendingPathComponent("tests/corpus/share_codes.json"))
            return try JSONDecoder().decode(File.self, from: data)
        } catch { fatalError("Could not read share_codes.json: \(error)") }
    }()

    static func summary(_ c: Character) throws -> Summary {
        try JSONDecoder().decode(Summary.self, from: try JSONEncoder().encode(c))
    }
}

@Suite struct ShareCodeTests {
    let rules = Fixtures.rules
    let engine = Fixtures.engine

    @Test func fingerprintMatchesPython() {
        // If this fails, run python3 tests/make_share_codes.py after a rules change
        #expect(Int(rules.fingerprint) == ShareVectors.file.rules_fingerprint)
        #expect(Int(ShareCode.formatVersion) == ShareVectors.file.format_version)
    }

    @Test(arguments: ShareVectors.file.valid)
    func validCodes(_ v: ShareVectors.Valid) throws {
        let request = v.request.characterRequest
        #expect(try ShareCode.encode(request, rules: rules) == v.code)
        let back = try ShareCode.decode(v.code, rules: rules)
        #expect(back.rulesMatch)
        #expect(back.request.seed == request.seed && back.request.level == request.level)
        #expect(back.request.race == request.race && back.request.className == request.className)
        #expect(back.request.locks == (try engine.checkLocks(request.locks)))
        #expect(try ShareVectors.summary(try engine.generateCharacter(back.request)) == v.character)
    }

    @Test(arguments: ShareVectors.file.invalid)
    func invalidCodes(_ v: ShareVectors.Invalid) {
        do {
            _ = try ShareCode.decode(v.code, rules: rules)
            Issue.record("\(v.code) decoded but should fail with \(v.error)")
        } catch let error as ShareCodeError {
            #expect(error.kind == v.error)
        } catch {
            Issue.record("Unexpected error \(error)")
        }
    }

    @Test func codesFoundInPastedText() throws {
        for p in ShareVectors.file.pasted {
            #expect(try ShareCode.decode(p.text, rules: rules) == ShareCode.decode(p.code, rules: rules), "\(p.text)")
        }
    }

    @Test func codeFromOtherRulesDecodesWithAWarning() throws {
        let back = try ShareCode.decode(ShareVectors.file.other_rules.code, rules: rules)
        #expect(!back.rulesMatch)
        #expect(back.request.seed == 4242 && back.request.race == "Elf" && back.request.className == "Fighter/Mage")
    }

    @Test func roundTripOnRandomRequests() throws {
        var rng = SplitMixForTests(state: 9)
        let races = rules.races.order
        for _ in 0..<2000 {
            let race = Bool.random(using: &rng) ? races.randomElement(using: &rng) : nil
            let classes = race.map { rules.races.races[$0]!.classes } ?? Array(rules.combinations.keys)
            let cls = Bool.random(using: &rng) ? classes.randomElement(using: &rng) : nil
            var locks = CharacterLocks()
            if Bool.random(using: &rng) {
                for a in Ability.allCases where Int.random(in: 0..<5, using: &rng) < 2 {
                    locks.abilities[a] = Int.random(in: 9...18, using: &rng)
                }
            }
            if Int.random(in: 0..<10, using: &rng) < 3 {
                let gender = Bool.random(using: &rng) ? "Male" : "Female"
                locks.gender = gender
                locks.name = (gender == "Male" ? rules.names.male : rules.names.female).randomElement(using: &rng)
            }
            let bits = [16, 40, 64].randomElement(using: &rng)!
            let seed = bits == 64 ? rng.next() : rng.next() >> UInt64(64 - bits)
            let request = CharacterRequest(seed: seed, level: Int.random(in: 1...20, using: &rng), race: race,
                                           className: cls, locks: locks)
            let back = try ShareCode.decode(try ShareCode.encode(request, rules: rules), rules: rules)
            #expect(back.request == request)
        }
    }

    @Test func badRequestsAreRefused() {
        #expect(throws: ShareCodeError.self) { try ShareCode.encode(CharacterRequest(seed: 1, level: 21), rules: rules) }
        #expect(throws: ShareCodeError.self) { try ShareCode.encode(CharacterRequest(seed: 1, race: "Orc"), rules: rules) }
        #expect(throws: ShareCodeError.self) {
            try ShareCode.encode(CharacterRequest(seed: 1, locks: CharacterLocks(abilities: [.STR: 19])), rules: rules)
        }
    }

    @Test func idsAreUniqueWithinEachList() {
        for list in [rules.races.order, Array(rules.combinations.keys), rules.names.male, rules.names.female] {
            #expect(Set(list.map(ShareCode.textID)).count == list.count)
        }
    }

    @Test func fingerprintIgnoresCarriageReturns() throws {
        var files: [String: Data] = [:]
        for name in RulesData.fileNames {
            let data = try Data(contentsOf: Fixtures.repoRoot.appendingPathComponent("rules").appendingPathComponent(name))
            files[name] = Data(String(decoding: data, as: UTF8.self).replacingOccurrences(of: "\n", with: "\r\n").utf8)
        }
        #expect(ShareCode.fingerprint(files: files, names: rules.names) == rules.fingerprint)
    }
}

/// SplitMix64, so the random round trip repeats.
struct SplitMixForTests: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
