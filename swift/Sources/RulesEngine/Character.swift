/// What to roll. Leave race or class empty to let the dice choose.
public struct CharacterRequest: Sendable, Hashable {
    public var seed: UInt64
    public var level: Int
    public var race: String?
    public var className: String?
    /// Parts of the character to keep while the rest is rolled.
    public var locks: CharacterLocks

    public init(seed: UInt64, level: Int = 1, race: String? = nil, className: String? = nil,
                locks: CharacterLocks = CharacterLocks()) {
        self.seed = seed
        self.level = level
        self.race = race
        self.className = className
        self.locks = locks
    }
}

/// Field locks, the same as the `locks` argument of rules_engine.generate_character.
/// A locked score is the score as rolled, before racial adjustments. Locked fields
/// still use up their dice, so a lock never changes how the rest is rolled.
public struct CharacterLocks: Sendable, Hashable, Encodable {
    public var abilities: [Ability: Int]
    public var gender: String?
    public var name: String?

    public init(abilities: [Ability: Int] = [:], gender: String? = nil, name: String? = nil) {
        self.abilities = abilities
        self.gender = gender
        self.name = name
    }

    public var isEmpty: Bool { abilities.isEmpty && gender == nil && name == nil }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: DynamicKey.self)
        if !abilities.isEmpty {
            var a = c.nestedContainer(keyedBy: DynamicKey.self, forKey: DynamicKey("abilities"))
            for ability in Ability.allCases {
                if let v = abilities[ability] { try a.encode(v, forKey: DynamicKey(ability.rawValue)) }
            }
        }
        try c.encodeIfPresent(gender, forKey: DynamicKey("gender"))
        try c.encodeIfPresent(name, forKey: DynamicKey("name"))
    }
}

/// The six scores, by ability.
public struct AbilityScores: Sendable, Hashable, Encodable {
    public var STR, DEX, CON, INT, WIS, CHA: Int

    public subscript(_ a: Ability) -> Int {
        get {
            switch a {
            case .STR: return STR
            case .DEX: return DEX
            case .CON: return CON
            case .INT: return INT
            case .WIS: return WIS
            case .CHA: return CHA
            }
        }
        set {
            switch a {
            case .STR: STR = newValue
            case .DEX: DEX = newValue
            case .CON: CON = newValue
            case .INT: INT = newValue
            case .WIS: WIS = newValue
            case .CHA: CHA = newValue
            }
        }
    }

    public var total: Int { STR + DEX + CON + INT + WIS + CHA }
}

/// One class of a character (a multiclass character has two or three).
public struct ClassLevel: Sendable, Hashable {
    public var className: String
    public var level: Int
    public var experience: Int
    /// The race's highest level for this class, if it has one.
    public var racialLimit: Int?
    public var limitedByRace: Bool
}

/// Saving throw targets: roll this number or higher on a d20.
public struct SavingThrows: Sendable, Hashable, Encodable {
    public var paralyzationPoisonDeath: Int
    public var rodStaffWand: Int
    public var petrificationPolymorph: Int
    public var breathWeapon: Int
    public var spell: Int

    public subscript(_ s: SavingThrow) -> Int {
        get {
            switch s {
            case .paralyzationPoisonDeath: return paralyzationPoisonDeath
            case .rodStaffWand: return rodStaffWand
            case .petrificationPolymorph: return petrificationPolymorph
            case .breathWeapon: return breathWeapon
            case .spell: return spell
            }
        }
        set {
            switch s {
            case .paralyzationPoisonDeath: paralyzationPoisonDeath = newValue
            case .rodStaffWand: rodStaffWand = newValue
            case .petrificationPolymorph: petrificationPolymorph = newValue
            case .breathWeapon: breathWeapon = newValue
            case .spell: spell = newValue
            }
        }
    }

    enum CodingKeys: String, CodingKey {
        case spell
        case paralyzationPoisonDeath = "paralyzation_poison_death"
        case rodStaffWand = "rod_staff_wand"
        case petrificationPolymorph = "petrification_polymorph"
        case breathWeapon = "breath_weapon"
    }
}

/// A named percentage, such as a thief's "open_locks" at 45.
public struct Skill: Sendable, Hashable {
    public var name: String
    public var percent: Int
}

/// What one class adds to the sheet. Fields a class does not have stay nil.
public struct ClassFeatures: Sendable, Hashable, Encodable {
    public var attacksPerRound: String?
    /// Fighter specialist attacks by weapon type. Outer nil: not a fighter. Inner nil:
    /// a multiclass fighter, who cannot specialise (the corpus records this as null).
    public var specialistAttacks: [String: String]??
    public var priestCastingLevel: Int?
    public var priestSpellSlots: [Int]?
    public var spheres: Spheres?
    /// Ranger hide in shadows and move silently, keyed by the column names in class_features.json.
    public var rangerStealth: [Skill]?
    public var school: WizardSchool?
    public var wizardSpellSlots: [Int]?
    public var mythos: Mythos?
    public var thiefSkills: [Skill]?
    public var backstabMultiplier: Int?
    public var bardSkills: [Skill]?

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: DynamicKey.self)
        try c.encodeIfPresent(attacksPerRound, forKey: DynamicKey("attacks_per_round"))
        if let s = specialistAttacks { try c.encode(s, forKey: DynamicKey("specialist_attacks")) }
        for skill in rangerStealth ?? [] { try c.encode(skill.percent, forKey: DynamicKey(skill.name)) }
        try c.encodeIfPresent(priestCastingLevel, forKey: DynamicKey("priest_casting_level"))
        try c.encodeIfPresent(priestSpellSlots, forKey: DynamicKey("priest_spell_slots"))
        try c.encodeIfPresent(spheres, forKey: DynamicKey("spheres"))
        try c.encodeIfPresent(school, forKey: DynamicKey("school"))
        try c.encodeIfPresent(wizardSpellSlots, forKey: DynamicKey("wizard_spell_slots"))
        try c.encodeIfPresent(mythos, forKey: DynamicKey("mythos"))
        if let t = thiefSkills { try c.encode(Self.dict(t), forKey: DynamicKey("thief_skills")) }
        try c.encodeIfPresent(backstabMultiplier, forKey: DynamicKey("backstab_multiplier"))
        if let b = bardSkills { try c.encode(Self.dict(b), forKey: DynamicKey("bard_skills")) }
    }

    private static func dict(_ skills: [Skill]) -> [String: Int] {
        Dictionary(skills.map { ($0.name, $0.percent) }, uniquingKeysWith: { $1 })
    }
}

/// A finished character. Encoding it gives the same JSON as
/// rules_engine.generate_character, which is how the corpus tests compare them.
public struct Character: Sendable, Hashable, Encodable {
    public var schema: Int
    public var seed: UInt64
    public var requestedLevel: Int
    /// The locks the character was rolled with (empty for most characters).
    public var locks: CharacterLocks = CharacterLocks()
    public var name: String
    public var gender: String
    public var race: String
    public var className: String
    /// Each class in the order the class name lists them (Fighter/Mage: fighter first).
    public var classLevels: [ClassLevel]
    public var alignment: String
    public var heightInches: Int
    public var weightPounds: Int
    public var age: Int
    /// Scores as rolled, before racial adjustments.
    public var rolledAbilities: AbilityScores
    /// Scores after racial adjustments (strength capped at 18).
    public var abilities: AbilityScores
    /// 1 to 100 for a warrior with 18 strength, otherwise 0.
    public var exceptionalStrength: Int
    /// Ability -> table column -> value, straight from abilities.json.
    public var abilityModifiers: [String: [String: JSONValue]]
    public var hitPoints: Int
    public var thac0: Int
    public var armor: String
    public var armorBaseAC: Int
    public var armorClass: Int
    public var savingThrows: SavingThrows
    /// Dwarves and halflings: bonus to saves against poison.
    public var poisonSaveBonus: Int
    public var weaponProficiencySlots: Int
    public var nonweaponProficiencySlots: Int
    public var specialAbilities: [String]
    /// Features by class name (the classes in `classLevels`).
    public var classFeatures: [String: ClassFeatures]

    enum CodingKeys: String, CodingKey {
        case schema, seed, request, name, gender, race, levels, experience, alignment, age, thac0, armor
        case className = "class"
        case limitedByRace = "limited_by_race"
        case heightInches = "height_inches"
        case weightPounds = "weight_pounds"
        case rolledAbilities = "rolled_abilities"
        case abilities
        case exceptionalStrength = "exceptional_strength"
        case abilityModifiers = "ability_modifiers"
        case hitPoints = "hit_points"
        case armorBaseAC = "armor_base_ac"
        case armorClass = "armor_class"
        case savingThrows = "saving_throws"
        case poisonSaveBonus = "poison_save_bonus"
        case weaponProficiencySlots = "weapon_proficiency_slots"
        case nonweaponProficiencySlots = "nonweapon_proficiency_slots"
        case specialAbilities = "special_abilities"
        case classFeatures = "class_features"
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(schema, forKey: .schema)
        try c.encode(seed, forKey: .seed)
        var request = c.nestedContainer(keyedBy: DynamicKey.self, forKey: .request)
        try request.encode(requestedLevel, forKey: DynamicKey("level"))
        if !locks.isEmpty { try request.encode(locks, forKey: DynamicKey("locks")) }
        try c.encode(name, forKey: .name)
        try c.encode(gender, forKey: .gender)
        try c.encode(race, forKey: .race)
        try c.encode(className, forKey: .className)
        try c.encode(Dictionary(uniqueKeysWithValues: classLevels.map { ($0.className, $0.level) }), forKey: .levels)
        try c.encode(Dictionary(uniqueKeysWithValues: classLevels.map { ($0.className, $0.experience) }), forKey: .experience)
        try c.encode(classLevels.filter(\.limitedByRace).map(\.className), forKey: .limitedByRace)
        try c.encode(alignment, forKey: .alignment)
        try c.encode(heightInches, forKey: .heightInches)
        try c.encode(weightPounds, forKey: .weightPounds)
        try c.encode(age, forKey: .age)
        try c.encode(rolledAbilities, forKey: .rolledAbilities)
        try c.encode(abilities, forKey: .abilities)
        try c.encode(exceptionalStrength, forKey: .exceptionalStrength)
        try c.encode(abilityModifiers, forKey: .abilityModifiers)
        try c.encode(hitPoints, forKey: .hitPoints)
        try c.encode(thac0, forKey: .thac0)
        try c.encode(armor, forKey: .armor)
        try c.encode(armorBaseAC, forKey: .armorBaseAC)
        try c.encode(armorClass, forKey: .armorClass)
        try c.encode(savingThrows, forKey: .savingThrows)
        try c.encode(poisonSaveBonus, forKey: .poisonSaveBonus)
        try c.encode(weaponProficiencySlots, forKey: .weaponProficiencySlots)
        try c.encode(nonweaponProficiencySlots, forKey: .nonweaponProficiencySlots)
        try c.encode(specialAbilities, forKey: .specialAbilities)
        var features = c.nestedContainer(keyedBy: DynamicKey.self, forKey: .classFeatures)
        for (name, f) in classFeatures { try features.encode(f, forKey: DynamicKey(name)) }
    }
}
