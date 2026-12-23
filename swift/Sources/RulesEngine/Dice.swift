/// Seeded dice that match `Dice` in rules_engine.py exactly: SplitMix64, with
/// rejection sampling so every roll is unbiased. The same seed gives the same
/// rolls in Python and Swift, which is what lets both engines share one corpus.
public struct Dice: Sendable {
    public private(set) var state: UInt64

    public init(seed: UInt64) { state = seed }

    /// A negative seed wraps the way Python's `seed & (2**64 - 1)` does.
    public init(seed: Int) { state = UInt64(bitPattern: Int64(seed)) }

    public mutating func next64() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// A whole number from `low` to `high`, both included.
    public mutating func randint(_ low: Int, _ high: Int) -> Int {
        precondition(high >= low, "randint needs high >= low")
        let n = UInt64(high - low + 1)
        let remainder = (UInt64.max % n &+ 1) % n          // 2^64 mod n
        while true {
            let x = next64()
            if remainder == 0 || x < 0 &- remainder {       // x < 2^64 - (2^64 mod n)
                return low + Int(x % n)
            }
        }
    }

    public mutating func choice<T>(_ items: [T]) -> T {
        items[randint(0, items.count - 1)]
    }

    /// Rolls dice written as "NdS", such as "3d6".
    public mutating func roll(_ notation: String) throws -> Int {
        let parts = notation.lowercased().split(separator: "d", omittingEmptySubsequences: false)
        guard parts.count == 2, let count = Int(parts[0]), let sides = Int(parts[1]), sides > 0 else {
            throw RulesError.badData("Dice '\(notation)' are not written as NdS")
        }
        var total = 0
        for _ in 0..<max(count, 0) { total += randint(1, sides) }
        return total
    }
}
