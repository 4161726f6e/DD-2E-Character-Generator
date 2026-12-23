import Foundation

/// Why a character could not be rolled. Messages match rules_engine.py.
public enum RulesError: Error, Equatable, Sendable, CustomStringConvertible {
    /// The request asks for something the rules do not allow.
    case invalidRequest(String)
    /// A rules file is missing a table or a value.
    case badData(String)

    public var description: String {
        switch self {
        case .invalidRequest(let m), .badData(let m): return m
        }
    }
}

/// The AD&D 2E rules engine: pure functions over `RulesData`, with no UI.
///
/// This is a line-by-line port of rules_engine.py. The order in which it rolls the
/// dice is part of the format: change it only together with the Python engine and
/// tests/corpus/characters.json.
public struct RulesEngine: Sendable {
    public static let schemaVersion = 1
    public let rules: RulesData

    public init(rules: RulesData) { self.rules = rules }

    /// Rolls one complete character. The same request always gives the same character.
    public func generateCharacter(_ request: CharacterRequest, maxTries: Int = 100_000) throws -> Character {
        let level = request.level
        guard (1...20).contains(level) else { throw RulesError.invalidRequest("Character level can only be 1-20") }
        let locks = try checkLocks(request.locks)
        var rng = Dice(seed: request.seed)
        var (rolled, raceName, scores, className) = try chooseRaceAndClass(&rng, race: request.race,
                                                                          className: request.className, maxTries: maxTries,
                                                                          lockedScores: locks.abilities)
        scores.STR = min(scores.STR, 18)
        let exceptional = try exceptionalStrength(&rng, className: className, race: raceName, strength: scores.STR)
        // Gender and name dice are drawn even when locked, as with scores.
        let rolledGender = rng.choice(["Male", "Female"])
        let gender = locks.gender ?? rolledGender
        let rolledName = rng.choice(rules.names.list(for: gender))
        let name = locks.name ?? rolledName
        let race = try self.race(raceName)
        let height = race.height.base(for: gender) + (try rng.roll(race.height.dice))
        let weight = race.weight.base(for: gender) + (try rng.roll(race.weight.dice))
        let levels = try classLevels(className, level: level, race: raceName)
        let age = race.age.base + level + (try rng.roll(race.age.dice))
        let alignment = rng.choice(try allowedAlignments(className, race: raceName))
        let hp = try hitPoints(&rng, levels: levels, con: scores.CON)
        let armor = rng.choice(try combination(className).armor)
        let mods = try abilityModifiers(scores, exceptional: exceptional, className: className)
        guard let armorAC = rules.equipment.armorAC[armor] else { throw RulesError.badData("equipment.json has no armour \(armor)") }
        guard let dexAC = mods["DEX"]?["defensive_adjustment"]?.intValue else {
            throw RulesError.badData("abilities.json has no DEX defensive_adjustment")
        }
        let (saves, poisonBonus) = try savingThrows(levels, race: raceName, con: scores.CON)
        let features = try classFeatures(&rng, className: className, levels: levels, race: raceName, scores: scores, armor: armor)
        return Character(
            schema: Self.schemaVersion, seed: request.seed, requestedLevel: level, locks: locks, name: name, gender: gender,
            race: raceName, className: className, classLevels: levels, alignment: alignment,
            heightInches: height, weightPounds: weight, age: age, rolledAbilities: rolled, abilities: scores,
            exceptionalStrength: exceptional, abilityModifiers: mods, hitPoints: hp, thac0: try thac0(levels),
            armor: armor, armorBaseAC: armorAC, armorClass: armorAC + dexAC, savingThrows: saves,
            poisonSaveBonus: poisonBonus,
            weaponProficiencySlots: try proficiencySlots(levels, weapon: true),
            nonweaponProficiencySlots: try proficiencySlots(levels, weapon: false),
            specialAbilities: race.specialAbilities, classFeatures: features)
    }

    // MARK: Lookups

    func race(_ name: String) throws -> Race {
        guard let r = rules.races.races[name] else { throw RulesError.badData("races.json has no race \(name)") }
        return r
    }

    func combination(_ name: String) throws -> ClassCombination {
        guard let c = rules.combinations[name] else { throw RulesError.badData("classes.json has no class choice \(name)") }
        return c
    }

    func singleClass(_ name: String) throws -> SingleClass {
        guard let c = rules.classes[name] else { throw RulesError.badData("classes.json has no class \(name)") }
        return c
    }

    func group(of singleClass: String) throws -> ClassGroup {
        let g = try self.singleClass(singleClass).group
        guard let group = rules.groups[g] else { throw RulesError.badData("class_groups.json has no group \(g)") }
        return group
    }

    func components(_ className: String) throws -> [String] { try combination(className).classes }

    func hasGroup(_ className: String, _ group: String) throws -> Bool {
        try components(className).contains { try singleClass($0).group == group }
    }

    func strengthKey(_ strength: Int, exceptional: Int) -> String {
        if strength == 18 && exceptional != 0 {
            for band in rules.abilities.exceptionalStrengthBands where exceptional <= band.max {
                return band.key
            }
        }
        return String(strength)
    }

    // MARK: Ability scores, race and class

    /// Checks the locks and returns them in the shape the character records
    /// (a name trimmed). Messages match rules_engine.check_locks.
    func checkLocks(_ locks: CharacterLocks) throws -> CharacterLocks {
        var out = locks
        for a in Ability.allCases {
            if let v = locks.abilities[a], !(3...18).contains(v) {
                throw RulesError.invalidRequest("Locked \(a.rawValue) must be 3 to 18.")
            }
        }
        if !locks.abilities.isEmpty {
            let free = Ability.allCases.count - locks.abilities.count
            let best = locks.abilities.values.reduce(0, +) + 18 * free
            if Double(best) / 6 < rules.abilities.rerollIfAverageBelow {
                throw RulesError.invalidRequest("Locked scores are too low to reach the minimum average.")
            }
        }
        if let g = locks.gender, g != "Male" && g != "Female" {
            throw RulesError.invalidRequest("Locked gender must be Male or Female.")
        }
        if let n = locks.name {
            let trimmed = n.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { throw RulesError.invalidRequest("Locked name can't be empty.") }
            out.name = trimmed
        }
        return out
    }

    /// 3d6 in order; the whole set is re-rolled while the average is below the floor.
    /// Locked scores replace their rolls, but their dice are still drawn.
    func rollAbilities(_ rng: inout Dice, locked: [Ability: Int] = [:]) throws -> AbilityScores {
        while true {
            var s = AbilityScores(STR: 0, DEX: 0, CON: 0, INT: 0, WIS: 0, CHA: 0)
            for a in Ability.allCases { s[a] = try rng.roll("3d6") }
            for (a, v) in locked { s[a] = v }
            if Double(s.total) / 6 >= rules.abilities.rerollIfAverageBelow { return s }
        }
    }

    func raceAllowed(_ name: String, _ scores: AbilityScores) throws -> Bool {
        let r = try race(name)
        for (a, v) in r.minimums where scores[try ability(a)] < v { return false }
        for (a, v) in r.maximums where scores[try ability(a)] > v { return false }
        return true
    }

    func allowedRaces(_ scores: AbilityScores) throws -> [String] {
        try rules.races.order.filter { try raceAllowed($0, scores) }
    }

    func adjustForRace(_ scores: AbilityScores, race name: String) throws -> AbilityScores {
        var adjusted = scores
        for (a, v) in try race(name).adjustments { adjusted[try ability(a)] += v }
        return adjusted
    }

    func ability(_ key: String) throws -> Ability {
        guard let a = Ability(rawValue: key) else { throw RulesError.badData("Unknown ability \(key)") }
        return a
    }

    func classAllowed(_ className: String, race: String, scores: AbilityScores) throws -> Bool {
        guard try self.race(race).classes.contains(className) else { return false }
        for c in try components(className) {
            for (a, v) in try singleClass(c).requirements where scores[try ability(a)] < v { return false }
        }
        return !(try allowedAlignments(className, race: race)).isEmpty
    }

    func allowedClasses(race: String, scores: AbilityScores) throws -> [String] {
        try self.race(race).classes.filter { try classAllowed($0, race: race, scores: scores) }
    }

    static let preferredClass: [Ability: String] = [.STR: "Fighter", .DEX: "Thief", .INT: "Mage", .WIS: "Cleric"]

    /// Demihumans lean towards the class that suits their best score; humans pick at random.
    func pickClass(_ rng: inout Dice, race: String, scores: AbilityScores) throws -> String? {
        let options = try allowedClasses(race: race, scores: scores)
        if options.isEmpty { return nil }
        if race != "Human" {
            var best = Ability.STR
            for a in Ability.allCases where scores[a] > scores[best] { best = a }   // first highest wins ties
            if let preferred = Self.preferredClass[best], options.contains(preferred) {
                if preferred == "Cleric" && options.contains("Priest") && rng.randint(1, 2) == 2 { return "Priest" }
                return preferred
            }
        }
        return rng.choice(options)
    }

    func allowedAlignments(_ className: String, race: String) throws -> [String] {
        var allowed = try self.race(race).alignments
        for c in try components(className) {
            let classAlignments = try singleClass(c).alignments
            allowed = allowed.filter { classAlignments.contains($0) }
        }
        return allowed
    }

    func chooseRaceAndClass(_ rng: inout Dice, race raceRequest: String?, className classRequest: String?,
                            maxTries: Int, lockedScores: [Ability: Int] = [:]) throws -> (AbilityScores, String, AbilityScores, String) {
        let races = rules.races.races
        if let r = raceRequest, races[r] == nil { throw RulesError.invalidRequest("Race \(r) is not a valid option.") }
        if let c = classRequest, rules.combinations[c] == nil { throw RulesError.invalidRequest("Class \(c) is not a valid option.") }
        if let r = raceRequest, let c = classRequest, races[r]?.classes.contains(c) != true {
            throw RulesError.invalidRequest("\(r) \(c) is not a valid option.")
        }
        if let c = classRequest, raceRequest == nil, !races.values.contains(where: { $0.classes.contains(c) }) {
            throw RulesError.invalidRequest("Class \(c) is not available to any race.")
        }
        for _ in 0..<maxTries {
            let rolled = try rollAbilities(&rng, locked: lockedScores)
            let options = try allowedRaces(rolled)
            let race: String
            if let r = raceRequest {
                if !options.contains(r) { continue }
                race = r
            } else {
                race = rng.choice(options)
            }
            let scores = try adjustForRace(rolled, race: race)
            if let c = classRequest {
                if !(try classAllowed(c, race: race, scores: scores)) { continue }
                return (rolled, race, scores, c)
            }
            if let picked = try pickClass(&rng, race: race, scores: scores) {
                return (rolled, race, scores, picked)
            }
        }
        throw RulesError.invalidRequest("Could not roll a character that meets the request.")
    }

    /// 1 to 100 for a warrior with 18 strength, unless the race forbids it.
    func exceptionalStrength(_ rng: inout Dice, className: String, race: String, strength: Int) throws -> Int {
        if strength == 18, try self.race(race).exceptionalStrength, try hasGroup(className, "warrior") {
            return rng.randint(1, 100)
        }
        return 0
    }

    // MARK: Levels and experience

    func levelLimit(_ singleClass: String, race: String) throws -> Int? {
        try self.singleClass(singleClass).levelLimits[race]
    }

    func levelForXP(_ singleClass: String, xp: Int) throws -> Int {
        let table = try self.singleClass(singleClass).xp
        var level = 1
        for (i, needed) in table.enumerated() {
            if i > 0 && needed < table[i - 1] { break }   // druid table restarts after 16th (hierophants)
            if xp >= needed { level = i + 1 }
        }
        return level
    }

    func xp(_ singleClass: String, atLevel level: Int) throws -> Int {
        let table = try self.singleClass(singleClass).xp
        guard (1...table.count).contains(level) else { throw RulesError.badData("No experience for \(singleClass) level \(level)") }
        return table[level - 1]
    }

    /// A single class stops at its racial limit. A multiclass character splits
    /// experience evenly: each class gets what the fastest class (among those not
    /// capped below the request) needs for the requested level.
    func classLevels(_ className: String, level: Int, race: String) throws -> [ClassLevel] {
        let parts = try components(className)
        if parts.count == 1 {
            let c = parts[0]
            let limit = try levelLimit(c, race: race)
            let lvl = limit.map { min(level, $0) } ?? level
            return [ClassLevel(className: c, level: lvl, experience: try xp(c, atLevel: lvl),
                               racialLimit: limit, limitedByRace: lvl < level)]
        }
        let open = try parts.filter { c in try levelLimit(c, race: race).map { $0 >= level } ?? true }
        let xpEach: Int
        if !open.isEmpty {
            xpEach = try open.map { try xp($0, atLevel: level) }.min()!
        } else {
            xpEach = try parts.map { try xp($0, atLevel: try levelLimit($0, race: race)!) }.max()!
        }
        return try parts.map { c in
            let limit = try levelLimit(c, race: race)
            let earned = try levelForXP(c, xp: xpEach)
            let lvl = limit.map { min(earned, $0) } ?? earned
            return ClassLevel(className: c, level: lvl, experience: xpEach, racialLimit: limit, limitedByRace: lvl < earned)
        }
    }

    // MARK: Hit points, THAC0, saves, proficiencies

    func conHPAdjustment(_ con: Int, singleClass: String) throws -> Int {
        let column = try group(of: singleClass).warriorConBonus == true ? "hit_point_adjustment_warrior" : "hit_point_adjustment"
        return try rules.abilities.int(.CON, column, String(con))
    }

    /// One die per level up to name level (CON added to each, never below 1), then a
    /// fixed bonus per level. A multiclass character divides the total by the number of classes.
    func hitPoints(_ rng: inout Dice, levels: [ClassLevel], con: Int) throws -> Int {
        var total = 0
        for cl in levels {
            let g = try group(of: cl.className)
            let adj = try conHPAdjustment(con, singleClass: cl.className)
            for _ in 0..<min(cl.level, g.hitDiceMax) { total += max(1, rng.randint(1, g.hitDie) + adj) }
            total += max(0, cl.level - g.hitDiceMax) * g.hpPerLevelAfter
        }
        return max(1, total / levels.count)
    }

    func groupValue(_ table: [Int], _ level: Int, _ what: String) throws -> Int {
        guard (1...table.count).contains(level) else { throw RulesError.badData("No \(what) for level \(level)") }
        return table[level - 1]
    }

    func thac0(_ levels: [ClassLevel]) throws -> Int {
        try levels.map { try groupValue(try group(of: $0.className).thac0, $0.level, "THAC0") }.min()!
    }

    /// The best of each class at its own level, less class and racial bonuses.
    func savingThrows(_ levels: [ClassLevel], race raceName: String, con: Int) throws -> (SavingThrows, Int) {
        var saves = SavingThrows(paralyzationPoisonDeath: 0, rodStaffWand: 0, petrificationPolymorph: 0, breathWeapon: 0, spell: 0)
        let bonus = try levels.map { try singleClass($0.className).saveBonus ?? 0 }.max()!
        for s in SavingThrow.allCases {
            let best = try levels.map { cl -> Int in
                guard let table = try group(of: cl.className).savingThrows[s.rawValue] else {
                    throw RulesError.badData("class_groups.json has no saving throw \(s.rawValue)")
                }
                return try groupValue(table, cl.level, s.rawValue)
            }.min()!
            saves[s] = best - bonus
        }
        let race = try self.race(raceName)
        let raceBonus = race.conSaveBonus.isEmpty ? 0 : (rules.races.conSaveBonusByCon[String(con)] ?? 0)
        for name in race.conSaveBonus {
            if let s = SavingThrow(rawValue: name) { saves[s] -= raceBonus }
        }
        return (saves, race.conSaveBonus.contains("poison") ? raceBonus : 0)
    }

    /// The best initial slots and the best progression of any of the character's classes.
    func proficiencySlots(_ levels: [ClassLevel], weapon: Bool) throws -> Int {
        let slots = try levels.map { cl -> (Int, Int) in
            let g = try group(of: cl.className)
            let p = weapon ? g.weaponProficiencies : g.nonweaponProficiencies
            return (p.initial, cl.level / p.levelsPerSlot)
        }
        return slots.map(\.0).max()! + slots.map(\.1).max()!
    }

    // MARK: Ability modifiers

    func abilityModifiers(_ scores: AbilityScores, exceptional: Int, className: String) throws -> [String: [String: JSONValue]] {
        let t = rules.abilities
        func columns(_ a: Ability, key: String) throws -> [String: JSONValue] {
            var out: [String: JSONValue] = [:]
            for column in (t.tables[a] ?? [:]).keys { out[column] = try t.value(a, column, key) }
            return out
        }
        let con = String(scores.CON)
        let warrior = try hasGroup(className, "warrior")
        return [
            "STR": try columns(.STR, key: strengthKey(scores.STR, exceptional: exceptional)),
            "DEX": try columns(.DEX, key: String(scores.DEX)),
            "CON": [
                "hit_point_adjustment": try t.value(.CON, warrior ? "hit_point_adjustment_warrior" : "hit_point_adjustment", con),
                "system_shock": try t.value(.CON, "system_shock", con),
                "resurrection_survival": try t.value(.CON, "resurrection_survival", con),
            ],
            "INT": try columns(.INT, key: String(scores.INT)),
            "WIS": try columns(.WIS, key: String(scores.WIS)),
            "CHA": try columns(.CHA, key: String(scores.CHA)),
        ]
    }

    // MARK: Spells

    func wizardSchool(_ rng: inout Dice, className: String, race: String, scores: AbilityScores) throws -> WizardSchool {
        let spells = rules.spells
        if try components(className).contains("Illusionist") { return spells.illusionist }
        if className != "Wizard" { return spells.generalMage }
        let options = try spells.wizardSchools.filter { s in
            try s.races.contains(race) && s.requires.allSatisfy { a, v in scores[try ability(a)] >= v }
        }
        if options.isEmpty { return spells.generalMage }
        let s = rng.choice(options)
        return WizardSchool(specialist: s.specialist, school: s.school, opposition: s.opposition)
    }

    func priestSlots(level: Int, wis: Int) throws -> [Int] {
        let p = rules.spells.priestSlots
        let table = wis >= 18 ? p.wis18Plus : wis == 17 ? p.wis17 : p.wisBelow17
        return try slotRow(table, level, "priest spell slots")
    }

    func slotRow<T>(_ table: [T], _ level: Int, _ what: String) throws -> T {
        guard (1...table.count).contains(level) else { throw RulesError.badData("No \(what) for level \(level)") }
        return table[level - 1]
    }

    func spheres(_ className: String) throws -> Spheres {
        guard let s = rules.spells.spheres[className] else { throw RulesError.badData("spells.json has no spheres for \(className)") }
        return s
    }

    // MARK: Thief and bard skills

    /// Discretionary points spread at random, the original generator's method.
    func spreadPoints(_ rng: inout Dice, skills: inout [String: Int], order: [String],
                      rules p: ClassFeatureTables.DiscretionaryPoints, level: Int) throws {
        func value(_ s: String) throws -> Int {
            guard let v = skills[s] else { throw RulesError.badData("No base value for skill \(s)") }
            return v
        }
        var points = p.firstLevel
        while points > 0 {
            let increase = rng.randint(1, p.firstLevelChunkMax)
            if increase <= points {
                var skill = rng.choice(order)
                while try value(skill) > p.firstLevelSkillCap { skill = rng.choice(order) }
                skills[skill]! += increase
                points -= increase
            }
        }
        points = p.perLevel * (level - 1)
        while points > 0 {
            var skill = rng.choice(order)
            if try value(skill) + 1 >= p.max {
                guard let room = try order.first(where: { try value($0) + 1 < p.max }) else { break }
                skill = room
            }
            skills[skill]! += 1
            points -= 1
        }
    }

    func adjustedThiefBase(race: String, dex: Int, armor: String) throws -> [String: Int] {
        let ts = rules.features.thiefSkills
        var skills = ts.base
        for table in [try self.race(race).thiefSkillAdjustments, ts.dexAdjustments[String(dex)] ?? [:],
                      ts.armorAdjustments[armor] ?? [:]] {
            for (k, v) in table {
                guard skills[k] != nil else { throw RulesError.badData("No base value for thief skill \(k)") }
                skills[k]! += v
            }
        }
        return skills
    }

    func ordered(_ skills: [String: Int], by order: [String]) -> [Skill] {
        let rest = skills.keys.filter { !order.contains($0) }.sorted()
        return (order + rest).compactMap { name in skills[name].map { Skill(name: name, percent: $0) } }
    }

    func thiefSkills(_ rng: inout Dice, race: String, level: Int, armor: String, dex: Int) throws -> [Skill] {
        let ts = rules.features.thiefSkills
        var skills = try adjustedThiefBase(race: race, dex: dex, armor: armor)
        try spreadPoints(&rng, skills: &skills, order: ts.order, rules: ts.discretionaryPoints, level: level)
        return ordered(skills, by: ts.order)
    }

    func bardSkills(_ rng: inout Dice, race: String, level: Int, armor: String, dex: Int) throws -> [Skill] {
        let bs = rules.features.bardSkills
        let base = try adjustedThiefBase(race: race, dex: dex, armor: armor)
        var skills: [String: Int] = [:]
        for k in bs.order {
            guard let b = base[k], let change = bs.baseChangeFromThief[k] else { throw RulesError.badData("No bard skill \(k)") }
            skills[k] = b + change
        }
        try spreadPoints(&rng, skills: &skills, order: bs.order, rules: bs.discretionaryPoints, level: level)
        return ordered(skills, by: bs.order)
    }

    // MARK: Class features

    func classFeatures(_ rng: inout Dice, className: String, levels: [ClassLevel], race: String,
                       scores: AbilityScores, armor: String) throws -> [String: ClassFeatures] {
        let single = levels.count == 1
        let fx = rules.features
        let spells = rules.spells
        var out: [String: ClassFeatures] = [:]
        for cl in levels {
            let c = cl.className, lvl = cl.level
            let groupName = try singleClass(c).group
            var f = ClassFeatures()
            if groupName == "warrior" { f.attacksPerRound = try slotRow(fx.warriorAttacksPerRound, lvl, "attacks per round") }
            if c == "Fighter" {
                if single {
                    let row = try slotRow(fx.fighterSpecialistAttacks.byLevel, lvl, "specialist attacks")
                    f.specialistAttacks = .some(Dictionary(zip(fx.fighterSpecialistAttacks.columns, row), uniquingKeysWith: { $1 }))
                } else {
                    f.specialistAttacks = .some(nil)
                }
            }
            if c == "Paladin" {
                f.priestCastingLevel = try slotRow(spells.paladin.castingLevel, lvl, "paladin casting level")
                f.priestSpellSlots = try slotRow(spells.paladin.slots, lvl, "paladin spell slots")
                f.spheres = try spheres("Paladin")
            }
            if c == "Ranger" {
                let row = try slotRow(fx.rangerStealth.byLevel, lvl, "ranger stealth")
                f.rangerStealth = zip(fx.rangerStealth.columns, row).map { Skill(name: $0, percent: $1) }
                f.priestCastingLevel = try slotRow(spells.ranger.castingLevel, lvl, "ranger casting level")
                f.priestSpellSlots = try slotRow(spells.ranger.slots, lvl, "ranger spell slots")
                f.spheres = try spheres("Ranger")
            }
            if groupName == "wizard" {
                f.school = try wizardSchool(&rng, className: className, race: race, scores: scores)
                f.wizardSpellSlots = try slotRow(spells.wizardSlots, lvl, "wizard spell slots")
            }
            if c == "Cleric" || c == "Druid" {
                f.spheres = try spheres(c)
                f.priestSpellSlots = try priestSlots(level: lvl, wis: scores.WIS)
            }
            if c == "Priest" {
                let m = rng.choice(spells.mythoi)
                f.mythos = m
                f.spheres = Spheres(major: m.majorSpheres, minor: m.minorSpheres)
                f.priestSpellSlots = try priestSlots(level: lvl, wis: scores.WIS)
            }
            if c == "Thief" {
                f.thiefSkills = try thiefSkills(&rng, race: race, level: lvl, armor: armor, dex: scores.DEX)
                f.backstabMultiplier = try slotRow(fx.backstabMultiplier, lvl, "backstab multiplier")
            }
            if c == "Bard" {
                f.bardSkills = try bardSkills(&rng, race: race, level: lvl, armor: armor, dex: scores.DEX)
                f.wizardSpellSlots = try slotRow(spells.bardSlots, lvl, "bard spell slots")
            }
            out[c] = f
        }
        return out
    }
}
