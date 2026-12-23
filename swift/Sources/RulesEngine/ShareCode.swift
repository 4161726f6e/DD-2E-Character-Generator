import Foundation

/// Why a share code could not be read. `kind` matches `ShareCodeError.kind` in
/// share_codes.py, so both test suites check the same cases.
public enum ShareCodeError: Error, Equatable, Sendable, CustomStringConvertible {
    case notACode
    case typo
    case cutShort
    case newerVersion
    case badValue(String)
    case unknownName(String)

    public var kind: String {
        switch self {
        case .notACode: return "not_a_code"
        case .typo: return "typo"
        case .cutShort: return "cut_short"
        case .newerVersion: return "newer_version"
        case .badValue: return "bad_value"
        case .unknownName: return "unknown_name"
        }
    }

    public var description: String {
        switch self {
        case .notACode: return "That doesn't look like a share code."
        case .typo: return "This share code has a typo: a character is wrong, missing or extra."
        case .cutShort: return "This share code is cut short."
        case .newerVersion: return "This share code comes from a newer version of the app."
        case .badValue(let m): return m
        case .unknownName(let what): return "This share code names a \(what) these rules don't have."
        }
    }
}

/// A share code read back: the request that rebuilds the character, and whether the
/// code was made with the same rules (if not, the same seed may roll differently).
public struct DecodedShareCode: Sendable, Hashable {
    public var request: CharacterRequest
    public var rulesMatch: Bool
}

/// Share codes such as `2E-04CV-8TMJ-45GM-HB4S-M8`: the request that built a character
/// (seed, level, the race and class asked for, and any field locks), so another copy of
/// the app, or `2E_character_generator.py -k`, rolls the identical character.
///
/// The format is the one in share_codes.py, byte for byte:
///
///     version (1) · rules fingerprint (2, big-endian)
///     level in bits 0-4 | race asked for 0x20 | class asked for 0x40 | locks 0x80
///     seed as a little-endian base-128 varint
///     [race id (2)] [class id (2)]            ids are 16-bit FNV-1a of the name
///     [lock mask (1): bits 0-5 STR..CHA, 0x40 gender, 0x80 name
///      locked scores as nibbles (score - 3), high nibble first, padded with 0
///      [gender (1): 0 Male, 1 Female]
///      [name: 0 or 1 + 16-bit id in the male or female list, or 2 + varint length + UTF-8]]
///     check (1): low byte of FNV-1a over everything before it
///
/// written in Crockford base32, grouped in fours after `2E-`.
public enum ShareCode {
    public static let formatVersion: UInt8 = 1
    public static let prefix = "2E-"
    static let alphabet = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ".utf8)

    // MARK: Hashes

    public static func fnv1a32<S: Sequence>(_ bytes: S, _ start: UInt32 = 0x811C_9DC5) -> UInt32 where S.Element == UInt8 {
        var h = start
        for b in bytes {
            h ^= UInt32(b)
            h = h &* 0x0100_0193
        }
        return h
    }

    static func fold16(_ h: UInt32) -> UInt16 { UInt16(h >> 16) ^ UInt16(h & 0xFFFF) }

    /// The 16-bit id of a race, class or name.
    public static func textID(_ text: String) -> UInt16 { fold16(fnv1a32(Array(text.utf8))) }

    /// The check over the rules files (carriage returns ignored) and the name lists,
    /// as `share_codes.rules_fingerprint` computes it.
    public static func fingerprint(files: [String: Data], names: RulesData.Names) -> UInt16 {
        var h: UInt32 = 0x811C_9DC5
        for name in RulesData.fileNames {
            var chunk = Array(name.utf8) + [0]
            chunk += (files[name] ?? Data()).filter { $0 != 0x0D }
            chunk.append(0)
            h = fnv1a32(chunk, h)
        }
        for list in [names.male, names.female] {
            h = fnv1a32(Array(list.joined(separator: "\n").utf8) + [0], h)
        }
        return fold16(h)
    }

    // MARK: Encode

    /// The code for a request. The request is checked first, so a code always decodes.
    public static func encode(_ request: CharacterRequest, rules: RulesData) throws -> String {
        try encode(request, rules: rules, fingerprint: rules.fingerprint)
    }

    static func encode(_ request: CharacterRequest, rules: RulesData, fingerprint: UInt16) throws -> String {
        guard (1...20).contains(request.level) else { throw ShareCodeError.badValue("Character level can only be 1-20") }
        if let r = request.race, rules.races.races[r] == nil {
            throw ShareCodeError.badValue("Race \(r) is not a valid option.")
        }
        if let c = request.className, rules.combinations[c] == nil {
            throw ShareCodeError.badValue("Class \(c) is not a valid option.")
        }
        let locks: CharacterLocks
        do { locks = try RulesEngine(rules: rules).checkLocks(request.locks) }
        catch { throw ShareCodeError.badValue(String(describing: error)) }

        var out: [UInt8] = [formatVersion, UInt8(fingerprint >> 8), UInt8(fingerprint & 0xFF)]
        out.append(UInt8(request.level) | (request.race != nil ? 0x20 : 0) | (request.className != nil ? 0x40 : 0)
                   | (locks.isEmpty ? 0 : 0x80))
        putVarint(&out, request.seed)
        for text in [request.race, request.className].compactMap({ $0 }) {
            let id = textID(text)
            out += [UInt8(id >> 8), UInt8(id & 0xFF)]
        }
        if !locks.isEmpty {
            var mask: UInt8 = 0
            for (bit, a) in Ability.allCases.enumerated() where locks.abilities[a] != nil { mask |= 1 << UInt8(bit) }
            if locks.gender != nil { mask |= 0x40 }
            if locks.name != nil { mask |= 0x80 }
            out.append(mask)
            var nibbles = Ability.allCases.compactMap { locks.abilities[$0].map { UInt8($0 - 3) } }
            if nibbles.count % 2 == 1 { nibbles.append(0) }
            for i in stride(from: 0, to: nibbles.count, by: 2) { out.append(nibbles[i] << 4 | nibbles[i + 1]) }
            if let g = locks.gender { out.append(g == "Male" ? 0 : 1) }
            if let name = locks.name {
                if rules.names.male.contains(name) || rules.names.female.contains(name) {
                    let id = textID(name)
                    out += [rules.names.male.contains(name) ? 0 : 1, UInt8(id >> 8), UInt8(id & 0xFF)]
                } else {
                    let raw = Array(name.utf8)
                    out.append(2)
                    putVarint(&out, UInt64(raw.count))
                    out += raw
                }
            }
        }
        out.append(UInt8(fnv1a32(out) & 0xFF))
        let body = toBase32(out)
        var groups: [String] = []
        var i = body.startIndex
        while i < body.endIndex {
            let j = body.index(i, offsetBy: 4, limitedBy: body.endIndex) ?? body.endIndex
            groups.append(String(body[i..<j]))
            i = j
        }
        return prefix + groups.joined(separator: "-")
    }

    // MARK: Decode

    /// Finds the code in pasted text: the first `2E-` followed by groups joined by
    /// dashes, or else the whole text with spaces and dashes left out. O, I and L
    /// count as 0, 1 and 1.
    public static func clean(_ text: String) -> String {
        let upper = Array(text.uppercased().unicodeScalars)
        func isCodeChar(_ s: Unicode.Scalar) -> Bool { ("0"..."9").contains(s) || ("A"..."Z").contains(s) }
        var body: [Unicode.Scalar] = []
        var found = false
        var i = 0
        while i + 3 < upper.count {
            if upper[i] == "2" && upper[i + 1] == "E" && upper[i + 2] == "-" && isCodeChar(upper[i + 3]) {
                var j = i + 3
                while j < upper.count {
                    if isCodeChar(upper[j]) { body.append(upper[j]); j += 1 }
                    else if upper[j] == "-" && j + 1 < upper.count && isCodeChar(upper[j + 1]) { j += 1 }
                    else { break }
                }
                found = true
                break
            }
            i += 1
        }
        if !found {
            body = upper.filter { $0 != "-" && !$0.properties.isWhitespace }
            if body.count >= 2 && body[0] == "2" && body[1] == "E" { body.removeFirst(2) }
        }
        return String(String.UnicodeScalarView(body.map { s -> Unicode.Scalar in
            switch s {
            case "O": return "0"
            case "I", "L": return "1"
            default: return s
            }
        }))
    }

    /// Reads a code (or text holding one) back into the request that rebuilds the character.
    public static func decode(_ text: String, rules: RulesData) throws -> DecodedShareCode {
        let body = clean(text)
        guard body.hasPrefix("0") else { throw ShareCodeError.notACode }
        let data = try fromBase32(body)
        guard data.count >= 6 else { throw ShareCodeError.cutShort }
        guard UInt8(fnv1a32(data.dropLast()) & 0xFF) == data.last else { throw ShareCodeError.typo }
        var r = Reader(bytes: Array(data.dropLast()))
        guard try r.byte() == formatVersion else { throw ShareCodeError.newerVersion }
        let madeWith = try r.u16()
        let head = try r.byte()
        let level = Int(head & 0x1F)
        guard (1...20).contains(level) else { throw ShareCodeError.badValue("This share code has a level outside 1-20.") }
        let seed = try r.varint()
        let race = head & 0x20 != 0 ? try find(rules.races.order, try r.u16(), "race") : nil
        let className = head & 0x40 != 0 ? try find(RollableClasses.all(rules), try r.u16(), "class") : nil
        var locks = CharacterLocks()
        if head & 0x80 != 0 {
            let mask = try r.byte()
            let locked = Ability.allCases.enumerated().filter { mask >> UInt8($0.offset) & 1 == 1 }.map(\.element)
            var nibbles: [UInt8] = []
            for _ in 0..<((locked.count + 1) / 2) {
                let b = try r.byte()
                nibbles += [b >> 4, b & 0x0F]
            }
            for (i, a) in locked.enumerated() { locks.abilities[a] = Int(nibbles[i]) + 3 }
            if mask & 0x40 != 0 {
                switch try r.byte() {
                case 0: locks.gender = "Male"
                case 1: locks.gender = "Female"
                default: throw ShareCodeError.badValue("This share code has an unknown gender.")
                }
            }
            if mask & 0x80 != 0 {
                switch try r.byte() {
                case 0: locks.name = try find(rules.names.male, try r.u16(), "name")
                case 1: locks.name = try find(rules.names.female, try r.u16(), "name")
                case 2:
                    let count = try r.varint()
                    guard let name = String(bytes: try r.take(count), encoding: .utf8) else {
                        throw ShareCodeError.badValue("This share code has a damaged name.")
                    }
                    locks.name = name
                default: throw ShareCodeError.badValue("This share code has a damaged name.")
                }
            }
            if locks.isEmpty { throw ShareCodeError.badValue("This share code has an empty lock list.") }
            do { locks = try RulesEngine(rules: rules).checkLocks(locks) }
            catch { throw ShareCodeError.badValue(String(describing: error)) }
        }
        guard r.atEnd else { throw ShareCodeError.badValue("This share code has extra characters at the end.") }
        if let race, let className, !(rules.races.races[race]?.classes.contains(className) ?? false) {
            throw ShareCodeError.badValue("\(race) \(className) is not a valid option.")
        }
        return DecodedShareCode(request: CharacterRequest(seed: seed, level: level, race: race, className: className,
                                                          locks: locks),
                                rulesMatch: madeWith == rules.fingerprint)
    }

    static func find(_ items: [String], _ id: UInt16, _ what: String) throws -> String {
        guard let hit = items.first(where: { textID($0) == id }) else { throw ShareCodeError.unknownName(what) }
        return hit
    }

    // MARK: Base32 and varints

    static func toBase32(_ bytes: [UInt8]) -> String {
        var out: [UInt8] = []
        var buffer: UInt32 = 0, bits = 0
        for b in bytes {
            buffer = buffer << 8 | UInt32(b)
            bits += 8
            while bits >= 5 {
                bits -= 5
                out.append(alphabet[Int(buffer >> UInt32(bits) & 0x1F)])
            }
            buffer &= (1 << UInt32(bits)) - 1
        }
        if bits > 0 { out.append(alphabet[Int(buffer << UInt32(5 - bits) & 0x1F)]) }
        return String(decoding: out, as: UTF8.self)
    }

    static func fromBase32(_ text: String) throws -> [UInt8] {
        var out: [UInt8] = []
        var buffer: UInt32 = 0, bits = 0
        for ch in text.utf8 {
            guard let v = alphabet.firstIndex(of: ch) else { throw ShareCodeError.notACode }
            buffer = buffer << 5 | UInt32(v)
            bits += 5
            if bits >= 8 {
                bits -= 8
                out.append(UInt8(buffer >> UInt32(bits) & 0xFF))
                buffer &= (1 << UInt32(bits)) - 1
            }
        }
        // Leftover bits are padding: fewer than 5 of them, all zero
        if bits >= 5 || buffer != 0 { throw ShareCodeError.typo }
        return out
    }

    static func putVarint(_ out: inout [UInt8], _ value: UInt64) {
        var n = value
        repeat {
            let b = UInt8(n & 0x7F)
            n >>= 7
            out.append(n != 0 ? b | 0x80 : b)
        } while n != 0
    }

    struct Reader {
        let bytes: [UInt8]
        var i = 0

        var atEnd: Bool { i == bytes.count }

        mutating func byte() throws -> UInt8 {
            guard i < bytes.count else { throw ShareCodeError.cutShort }
            defer { i += 1 }
            return bytes[i]
        }

        mutating func u16() throws -> UInt16 { UInt16(try byte()) << 8 | UInt16(try byte()) }

        mutating func varint() throws -> UInt64 {
            var n: UInt64 = 0, shift: UInt64 = 0
            while true {
                let b = try byte()
                let part = UInt64(b & 0x7F)
                if shift == 63 && part > 1 { throw ShareCodeError.badValue("This share code has a seed that is too large.") }
                n |= part << shift
                if b & 0x80 == 0 { return n }
                shift += 7
                if shift > 63 { throw ShareCodeError.badValue("This share code has a seed that is too large.") }
            }
        }

        mutating func take(_ count: UInt64) throws -> [UInt8] {
            guard count <= UInt64(bytes.count - i) else { throw ShareCodeError.cutShort }
            defer { i += Int(count) }
            return Array(bytes[i..<(i + Int(count))])
        }
    }
}

/// Every class name the rules know, in a fixed order.
enum RollableClasses {
    static func all(_ rules: RulesData) -> [String] { rules.combinations.keys.sorted() }
}
