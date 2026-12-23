// dd2e-rules: rolls characters with the Swift engine and prints them as JSON, one per
// line, in the same format as `rules_engine.generate_character`. Used to compare the
// Swift and Python engines on many seeds.
//
//   swift run dd2e-rules --rules rules --seed 1000 --count 5 --level 9 [--race Elf] [--class Fighter/Mage]
//                        [--lock-STR 17 ...] [--lock-gender Female] [--lock-name Ada]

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

do {
    let engine = RulesEngine(rules: try RulesData(rulesDirectory: rulesDir))
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    for i in 0..<UInt64(max(count, 0)) {
        let request = CharacterRequest(seed: seed &+ i, level: level, race: options["race"], className: options["class"],
                                       locks: locks)
        let line = try encoder.encode(try engine.generateCharacter(request))
        FileHandle.standardOutput.write(line + Data("\n".utf8))
    }
} catch {
    fail("Error: \(error)")
}
