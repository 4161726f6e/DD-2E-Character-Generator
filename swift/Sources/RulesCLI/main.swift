// dd2e-rules: rolls characters with the Swift engine and prints them as JSON, one per
// line, in the same format as `rules_engine.generate_character`. Used to compare the
// Swift and Python engines on many seeds.
//
//   swift run dd2e-rules --rules rules --seed 1000 --count 5 --level 9 [--race Elf] [--class Fighter/Mage]
//                        [--lock-STR 17 ...] [--lock-gender Female] [--lock-name Ada] [--output code]
//   swift run dd2e-rules --rules rules --code-file codes.txt     (rebuilds each share code in the file)
//
// --output code prints each character's share code instead of its JSON.

import Foundation
import RulesEngine

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(2)
}

var options: [String: String] = [:]
var args = Array(CommandLine.arguments.dropFirst())
while !args.isEmpty {
    let key = args.removeFirst()
    guard key.hasPrefix("--"), !args.isEmpty else { fail("Usage: dd2e-rules --rules DIR [--seed N] [--count N] [--level N] [--race R] [--class C]") }
    options[String(key.dropFirst(2))] = args.removeFirst()
}

let rulesDir = URL(fileURLWithPath: options["rules"] ?? "rules")
guard let seed = UInt64(options["seed"] ?? "1"), let count = Int(options["count"] ?? "1"),
      let level = Int(options["level"] ?? "1") else { fail("--seed, --count and --level take whole numbers") }

var locks = CharacterLocks(gender: options["lock-gender"], name: options["lock-name"])
for a in Ability.allCases {
    guard let text = options["lock-" + a.rawValue] else { continue }
    guard let v = Int(text) else { fail("--lock-\(a.rawValue) takes a whole number") }
    locks.abilities[a] = v
}

let outputCodes = options["output"] == "code"

do {
    let rules = try RulesData(rulesDirectory: rulesDir)
    let engine = RulesEngine(rules: rules)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    func emit(_ text: Data) { FileHandle.standardOutput.write(text + Data("\n".utf8)) }
    if let file = options["code-file"] {
        for code in try String(contentsOfFile: file, encoding: .utf8).split(separator: "\n") where !code.isEmpty {
            let decoded = try ShareCode.decode(String(code), rules: rules)
            if !decoded.rulesMatch { FileHandle.standardError.write(Data("Note: \(code) was made with other rules\n".utf8)) }
            emit(try encoder.encode(try engine.generateCharacter(decoded.request)))
        }
        exit(0)
    }
    for i in 0..<UInt64(max(count, 0)) {
        let request = CharacterRequest(seed: seed &+ i, level: level, race: options["race"], className: options["class"],
                                       locks: locks)
        if outputCodes {
            emit(Data(try ShareCode.encode(request, rules: rules).utf8))
        } else {
            emit(try encoder.encode(try engine.generateCharacter(request)))
        }
    }
} catch {
    fail("Error: \(error)")
}
