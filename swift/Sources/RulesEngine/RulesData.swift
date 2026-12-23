import Foundation

/// The six ability scores, in the order the generator rolls them.
public enum Ability: String, CaseIterable, Codable, Sendable {
    case STR, DEX, CON, INT, WIS, CHA
}

/// The five saving throw categories, in the order rules_engine.py uses.
public enum SavingThrow: String, CaseIterable, Codable, Sendable {
    case paralyzationPoisonDeath = "paralyzation_poison_death"
    case rodStaffWand = "rod_staff_wand"
    case petrificationPolymorph = "petrification_polymorph"
    case breathWeapon = "breath_weapon"
    case spell
}

/// Every table in rules/*.json plus the two name lists. Load it once and share it.
public struct RulesData: Sendable {
    public let abilities: AbilityTables
    public let races: RaceTables
    public let classes: [String: SingleClass]
    public let combinations: [String: ClassCombination]
    public let groups: [String: ClassGroup]
    public let features: ClassFeatureTables
    public let spells: SpellTables
    public let equipment: EquipmentTables
    /// Nonweapon proficiency groups. The engine does not roll these yet, so they are kept as raw JSON.
    public let nonweaponProficiencies: JSONValue
    public let names: Names
    /// A 16-bit check over the rules files and name lists. Share codes carry it, so a
    /// code made with other rules can say so (the same seed may roll differently).
    public let fingerprint: UInt16

    public struct Names: Sendable {
        public let male: [String]
        public let female: [String]

        public init(male: [String], female: [String]) {
            self.male = male
            self.female = female
        }

        func list(for gender: String) -> [String] { gender == "Female" ? female : male }

        /// Reads a name list the way rules_engine.load_names does: one name per line,
        /// blank lines skipped, a leading byte order mark ignored.
        public static func parse(_ text: String) -> [String] {
            var body = text
            if body.hasPrefix("\u{FEFF}") { body.removeFirst() }
            body = body.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
            return body.split(separator: "\n", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
    }

    /// The JSON files the engine reads, by file name.
    public static let fileNames = [
        "abilities.json", "races.json", "classes.json", "class_groups.json",
        "class_features.json", "spells.json", "equipment.json", "nonweapon_proficiencies.json",
    ]

    /// Loads the rules from a folder holding the files in `fileNames` (the repository's
    /// `rules/` folder, or a copy bundled in an app). The name lists are read from
    /// `namesDirectory`, which defaults to the folder above `rulesDirectory`.
    public init(rulesDirectory: URL, namesDirectory: URL? = nil) throws {
        var files: [String: Data] = [:]
        for name in Self.fileNames {
            files[name] = try Data(contentsOf: rulesDirectory.appendingPathComponent(name))
        }
        let namesDir = namesDirectory ?? rulesDirectory.deletingLastPathComponent()
        let male = try String(contentsOf: namesDir.appendingPathComponent("male_names.txt"), encoding: .utf8)
        let female = try String(contentsOf: namesDir.appendingPathComponent("female_names.txt"), encoding: .utf8)
        try self.init(files: files, names: Names(male: Names.parse(male), female: Names.parse(female)))
    }

    /// Builds the rules from file contents, for an app that reads them its own way.
    public init(files: [String: Data], names: Names) throws {
        func file<T: Decodable>(_ name: String, as type: T.Type) throws -> T {
            guard let data = files[name] else { throw RulesError.badData("Missing rules file \(name)") }
            do { return try JSONDecoder().decode(T.self, from: data) }
            catch { throw RulesError.badData("Could not read \(name): \(error)") }
        }
        abilities = try file("abilities.json", as: AbilityTables.self)
        races = try file("races.json", as: RaceTables.self)
        let classData = try file("classes.json", as: ClassTables.self)
        classes = classData.classes
        combinations = classData.combinations
        groups = try file("class_groups.json", as: GroupTables.self).groups
        features = try file("class_features.json", as: ClassFeatureTables.self)
        spells = try file("spells.json", as: SpellTables.self)
        equipment = try file("equipment.json", as: EquipmentTables.self)
        nonweaponProficiencies = try file("nonweapon_proficiencies.json", as: JSONValue.self)
        guard !names.male.isEmpty, !names.female.isEmpty else { throw RulesError.badData("A name list is empty") }
        self.names = names
        fingerprint = ShareCode.fingerprint(files: files, names: names)
    }
}

// MARK: - abilities.json

public struct AbilityTables: Decodable, Sendable {
    public let rerollIfAverageBelow: Double
    public let exceptionalStrengthBands: [ExceptionalStrengthBand]
    /// Ability -> column -> score (as text, "18/01-50" for exceptional strength) -> value.
    public let tables: [Ability: [String: [String: JSONValue]]]

    public struct ExceptionalStrengthBand: Decodable, Sendable {
        public let max: Int
        public let key: String
    }

    private struct Rolling: Decodable {
        let rerollIfAverageBelow: Double
        enum CodingKeys: String, CodingKey { case rerollIfAverageBelow = "reroll_if_average_below" }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: DynamicKey.self)
        rerollIfAverageBelow = try c.decode(Rolling.self, forKey: DynamicKey("rolling")).rerollIfAverageBelow
        exceptionalStrengthBands = try c.decode([ExceptionalStrengthBand].self, forKey: DynamicKey("exceptional_strength_bands"))
        var t: [Ability: [String: [String: JSONValue]]] = [:]
        for a in Ability.allCases {
            t[a] = try c.decode([String: [String: JSONValue]].self, forKey: DynamicKey(a.rawValue))
        }
        tables = t
    }

    /// One cell, such as CON "hit_point_adjustment" at "15".
    public func value(_ ability: Ability, _ column: String, _ key: String) throws -> JSONValue {
        guard let col = tables[ability]?[column] else {
            throw RulesError.badData("abilities.json has no \(ability.rawValue) column \(column)")
        }
        guard let v = col[key] else {
            throw RulesError.badData("abilities.json \(ability.rawValue) \(column) has no entry for \(key)")
        }
        return v
    }

    public func int(_ ability: Ability, _ column: String, _ key: String) throws -> Int {
        guard let i = try value(ability, column, key).intValue else {
            throw RulesError.badData("abilities.json \(ability.rawValue) \(column) \(key) is not a number")
        }
        return i
    }
}

// MARK: - races.json

public struct RaceTables: Decodable, Sendable {
    public let order: [String]
    public let conSaveBonusByCon: [String: Int]
    public let races: [String: Race]

    enum CodingKeys: String, CodingKey {
        case order, races
        case conSaveBonusByCon = "con_save_bonus_by_con"
    }
}

public struct Race: Decodable, Sendable {
    public let minimums: [String: Int]
    public let maximums: [String: Int]
    public let adjustments: [String: Int]
    public let classes: [String]
    public let alignments: [String]
    public let specialAbilities: [String]
    public let thiefSkillAdjustments: [String: Int]
    public let conSaveBonus: [String]
    public let exceptionalStrength: Bool
    public let height: BodyDice
    public let weight: BodyDice
    public let age: AgeDice
    public let note: String?

    public struct BodyDice: Decodable, Sendable {
        public let male: Int
        public let female: Int
        public let dice: String
        enum CodingKeys: String, CodingKey { case male = "Male", female = "Female", dice }
        func base(for gender: String) -> Int { gender == "Female" ? female : male }
    }

    public struct AgeDice: Decodable, Sendable {
        public let base: Int
        public let dice: String
    }

    enum CodingKeys: String, CodingKey {
        case minimums, maximums, adjustments, classes, alignments, height, weight, age, note
        case specialAbilities = "special_abilities"
        case thiefSkillAdjustments = "thief_skill_adjustments"
        case conSaveBonus = "con_save_bonus"
        case exceptionalStrength = "exceptional_strength"
    }
}

// MARK: - classes.json

struct ClassTables: Decodable {
    let classes: [String: SingleClass]
    let combinations: [String: ClassCombination]
}

public struct SingleClass: Decodable, Sendable {
    public let group: String
    public let requirements: [String: Int]
    public let alignments: [String]
    /// Experience needed for each level, indexed by level - 1.
    public let xp: [Int]
    public let saveBonus: Int?
    /// Highest level by race (DMG Table 7). A race not listed has no limit.
    public let levelLimits: [String: Int]
    public let note: String?

    enum CodingKeys: String, CodingKey {
        case group, requirements, alignments, xp, note
        case saveBonus = "save_bonus"
        case levelLimits = "level_limits"
    }
}

public struct ClassCombination: Decodable, Sendable {
    public let classes: [String]
    public let armor: [String]
    public let weapons: String
}

// MARK: - class_groups.json

struct GroupTables: Decodable {
    let groups: [String: ClassGroup]

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: DynamicKey.self)
        var g: [String: ClassGroup] = [:]
        for key in c.allKeys where !key.stringValue.hasPrefix("_") {
            g[key.stringValue] = try c.decode(ClassGroup.self, forKey: key)
        }
        groups = g
    }
}

public struct ClassGroup: Decodable, Sendable {
    public let hitDie: Int
    public let hitDiceMax: Int
    public let hpPerLevelAfter: Int
    public let thac0: [Int]
    public let savingThrows: [String: [Int]]
    public let weaponProficiencies: ProficiencySlots
    public let nonweaponProficiencies: ProficiencySlots
    public let exceptionalStrength: Bool?
    public let warriorConBonus: Bool?

    public struct ProficiencySlots: Decodable, Sendable {
        public let initial: Int
        public let levelsPerSlot: Int
        enum CodingKeys: String, CodingKey { case initial, levelsPerSlot = "levels_per_slot" }
    }

    enum CodingKeys: String, CodingKey {
        case thac0
        case hitDie = "hit_die"
        case hitDiceMax = "hit_dice_max"
        case hpPerLevelAfter = "hp_per_level_after"
        case savingThrows = "saving_throws"
        case weaponProficiencies = "weapon_proficiencies"
        case nonweaponProficiencies = "nonweapon_proficiencies"
        case exceptionalStrength = "exceptional_strength"
        case warriorConBonus = "warrior_con_bonus"
    }
}

// MARK: - class_features.json

public struct ClassFeatureTables: Decodable, Sendable {
    public let warriorAttacksPerRound: [String]
    public let fighterSpecialistAttacks: ColumnTable<String>
    public let rangerStealth: ColumnTable<Int>
    public let thiefSkills: ThiefSkillTables
    public let bardSkills: BardSkillTables
    public let backstabMultiplier: [Int]

    public struct ColumnTable<Value: Decodable & Sendable>: Decodable, Sendable {
        public let columns: [String]
        public let byLevel: [[Value]]
        enum CodingKeys: String, CodingKey { case columns, byLevel = "by_level" }
    }

    public struct DiscretionaryPoints: Decodable, Sendable {
        public let firstLevel: Int
        public let perLevel: Int
        public let firstLevelChunkMax: Int
        public let firstLevelSkillCap: Int
        public let max: Int
        enum CodingKeys: String, CodingKey {
            case max
            case firstLevel = "first_level"
            case perLevel = "per_level"
            case firstLevelChunkMax = "first_level_chunk_max"
            case firstLevelSkillCap = "first_level_skill_cap"
        }
    }

    public struct ThiefSkillTables: Decodable, Sendable {
        public let order: [String]
        public let base: [String: Int]
        public let dexAdjustments: [String: [String: Int]]
        public let armorAdjustments: [String: [String: Int]]
        public let discretionaryPoints: DiscretionaryPoints
        enum CodingKeys: String, CodingKey {
            case order, base
            case dexAdjustments = "dex_adjustments"
            case armorAdjustments = "armor_adjustments"
            case discretionaryPoints = "discretionary_points"
        }
    }

    public struct BardSkillTables: Decodable, Sendable {
        public let order: [String]
        public let baseChangeFromThief: [String: Int]
        public let discretionaryPoints: DiscretionaryPoints
        enum CodingKeys: String, CodingKey {
            case order
            case baseChangeFromThief = "base_change_from_thief"
            case discretionaryPoints = "discretionary_points"
        }
    }

    enum CodingKeys: String, CodingKey {
        case warriorAttacksPerRound = "warrior_attacks_per_round"
        case fighterSpecialistAttacks = "fighter_specialist_attacks"
        case rangerStealth = "ranger_stealth"
        case thiefSkills = "thief_skills"
        case bardSkills = "bard_skills"
        case backstabMultiplier = "backstab_multiplier"
    }
}

// MARK: - spells.json

public struct SpellTables: Decodable, Sendable {
    public let wizardSlots: [[Int]]
    public let priestSlots: PriestSlots
    public let paladin: HalfCaster
    public let ranger: HalfCaster
    public let bardSlots: [[Int]]
    public let generalMage: WizardSchool
    public let illusionist: WizardSchool
    public let wizardSchools: [WizardSchoolOption]
    public let spheres: [String: Spheres]
    public let mythoi: [Mythos]

    public struct PriestSlots: Decodable, Sendable {
        public let wisBelow17: [[Int]]
        public let wis17: [[Int]]
        public let wis18Plus: [[Int]]
        enum CodingKeys: String, CodingKey {
            case wisBelow17 = "wis_below_17", wis17 = "wis_17", wis18Plus = "wis_18_plus"
        }
    }

    public struct HalfCaster: Decodable, Sendable {
        public let castingLevel: [Int]
        public let slots: [[Int]]
        enum CodingKeys: String, CodingKey { case slots, castingLevel = "casting_level" }
    }

    public struct WizardSchoolOption: Decodable, Sendable {
        public let specialist: String
        public let school: String
        public let opposition: String
        public let races: [String]
        public let requires: [String: Int]
    }

    enum CodingKeys: String, CodingKey {
        case paladin, ranger, illusionist, spheres, mythoi
        case wizardSlots = "wizard_slots"
        case priestSlots = "priest_slots"
        case bardSlots = "bard_slots"
        case generalMage = "general_mage"
        case wizardSchools = "wizard_schools"
    }
}

public struct WizardSchool: Codable, Sendable, Hashable {
    public let specialist: String
    public let school: String
    public let opposition: String
}

public struct Spheres: Codable, Sendable, Hashable {
    public let major: [String]
    public let minor: [String]
}

public struct Mythos: Codable, Sendable, Hashable {
    public let deity: String
    public let majorSpheres: [String]
    public let minorSpheres: [String]
    public let grantedPower: String
    public let weapons: [String]
    enum CodingKeys: String, CodingKey {
        case deity, weapons
        case majorSpheres = "major_spheres"
        case minorSpheres = "minor_spheres"
        case grantedPower = "granted_power"
    }
}

// MARK: - equipment.json

public struct EquipmentTables: Decodable, Sendable {
    public let armorAC: [String: Int]
    public let weaponLists: [String: [String]]
    enum CodingKeys: String, CodingKey { case armorAC = "armor_ac", weaponLists = "weapon_lists" }
}
