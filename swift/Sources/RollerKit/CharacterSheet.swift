import Foundation
import RulesEngine

/// One line of the character detail screen.
public struct SheetRow: Hashable, Sendable, Identifiable {
    public var id: String { label }
    public var label: String
    public var value: String
    /// A second, smaller line, such as an ability's modifiers.
    public var detail: String?
    /// The field this row's lock button controls, if it has one.
    public var lock: LockableField?

    public init(_ label: String, _ value: String, detail: String? = nil, lock: LockableField? = nil) {
        self.label = label
        self.value = value
        self.detail = detail
        self.lock = lock
    }
}

public struct SheetSection: Hashable, Sendable, Identifiable {
    public var id: String { title }
    public var title: String
    public var rows: [SheetRow]
    public var footer: String?
}

/// Everything the character detail screen shows, as plain text, so the screen only
/// lays it out and the wording is tested without a Mac.
public struct CharacterSheet: Sendable, Hashable {
    public var title: String
    public var subtitle: String
    public var sections: [SheetSection]

    /// What the Swift engine doesn't roll yet, shown at the end of the sheet.
    public static let notRolledYet = "Weapon and nonweapon proficiency picks and spell picks are not rolled yet; the slots above show how many the character gets."

    public init(_ c: Character) {
        title = c.name
        subtitle = "\(c.gender) \(c.race) \(c.className)"
        var s: [SheetSection] = []
        s.append(SheetSection(title: "Character", rows: Self.identity(c), footer: nil))
        let rolledNote = c.rolledAbilities == c.abilities ? nil
            : "Locking a score keeps the score as rolled, before the race's adjustment."
        s.append(SheetSection(title: "Abilities", rows: Ability.allCases.map { Self.abilityRow(c, $0) }, footer: rolledNote))
        s.append(SheetSection(title: "Combat", rows: Self.combat(c), footer: nil))
        s.append(SheetSection(title: "Saving throws", rows: Self.saves(c),
                              footer: c.poisonSaveBonus > 0 ? "Includes +\(c.poisonSaveBonus) against poison." : nil))
        for cl in c.classLevels {
            guard let f = c.classFeatures[cl.className] else { continue }
            let rows = Self.features(f)
            if !rows.isEmpty { s.append(SheetSection(title: cl.className, rows: rows, footer: nil)) }
        }
        if !c.specialAbilities.isEmpty {
            s.append(SheetSection(title: "\(c.race) abilities",
                                  rows: c.specialAbilities.enumerated().map { SheetRow("\($0.offset + 1)", $0.element) },
                                  footer: nil))
        }
        s.append(SheetSection(title: "Proficiencies", rows: [
            SheetRow("Weapon slots", String(c.weaponProficiencySlots)),
            SheetRow("Nonweapon slots", String(c.nonweaponProficiencySlots)),
        ], footer: Self.notRolledYet))
        sections = s
    }

    // MARK: Sections

    static func identity(_ c: Character) -> [SheetRow] {
        var rows = [
            SheetRow("Name", c.name, lock: .name),
            SheetRow("Gender", c.gender, lock: .gender),
            SheetRow("Race", c.race, lock: .race),
            SheetRow("Class", c.className, lock: .className),
        ]
        for cl in c.classLevels {
            let label = c.classLevels.count == 1 ? "Level" : "\(cl.className) level"
            var detail = "\(grouped(cl.experience)) XP"
            if cl.limitedByRace, let limit = cl.racialLimit { detail += ", \(c.race) limit \(limit)" }
            rows.append(SheetRow(label, String(cl.level), detail: detail))
        }
        rows += [
            SheetRow("Alignment", c.alignment),
            SheetRow("Age", "\(c.age)"),
            SheetRow("Height", "\(c.heightInches / 12)′ \(c.heightInches % 12)″"),
            SheetRow("Weight", "\(c.weightPounds) lb"),
        ]
        return rows
    }

    static let abilityNames: [Ability: String] = [
        .STR: "Strength", .DEX: "Dexterity", .CON: "Constitution",
        .INT: "Intelligence", .WIS: "Wisdom", .CHA: "Charisma",
    ]

    enum Format { case signed, plain, percent, pounds, noneIfZero }

    /// The modifier columns shown under each score, in reading order.
    static let modifierColumns: [Ability: [(String, String, Format)]] = [
        .STR: [("hit_probability", "Hit", .signed), ("damage_adjustment", "Damage", .signed),
               ("weight_allowance", "Weight allowance", .pounds), ("maximum_press", "Max press", .pounds),
               ("open_doors", "Open doors", .plain), ("bend_bars_lift_gates", "Bend bars", .percent)],
        .DEX: [("reaction_adjustment", "Reaction", .signed), ("missile_attack_adjustment", "Missile", .signed),
               ("defensive_adjustment", "AC", .signed)],
        .CON: [("hit_point_adjustment", "HP per die", .signed), ("system_shock", "System shock", .percent),
               ("resurrection_survival", "Resurrection", .percent)],
        .INT: [("languages", "Languages", .plain), ("max_spell_level", "Max spell level", .plain),
               ("chance_to_learn_spell", "Learn spell", .percent), ("max_spells_per_level", "Spells per level", .plain),
               ("illusion_immunity", "Illusion immunity", .noneIfZero)],
        .WIS: [("magical_defense_adjustment", "Magic defense", .signed), ("bonus_spells", "Bonus spells", .noneIfZero),
               ("spell_failure", "Spell failure", .percent)],
        .CHA: [("max_henchmen", "Henchmen", .plain), ("loyalty_base", "Loyalty", .signed),
               ("reaction_adjustment", "Reaction", .signed)],
    ]

    static func abilityRow(_ c: Character, _ a: Ability) -> SheetRow {
        var value = String(c.abilities[a])
        if a == .STR && c.exceptionalStrength > 0 {
            value += "/" + (c.exceptionalStrength == 100 ? "00" : pad2(c.exceptionalStrength))
        }
        let mods = c.abilityModifiers[a.rawValue] ?? [:]
        var parts: [String] = []
        for (key, label, format) in modifierColumns[a] ?? [] {
            guard let v = mods[key], let text = formatted(v, format) else { continue }
            parts.append("\(label) \(text)")
        }
        if c.rolledAbilities[a] != c.abilities[a] { parts.append("rolled \(c.rolledAbilities[a])") }
        return SheetRow(abilityNames[a] ?? a.rawValue, value, detail: parts.joined(separator: " · "), lock: .ability(a))
    }

    static func combat(_ c: Character) -> [SheetRow] {
        var rows = [
            SheetRow("Hit points", String(c.hitPoints)),
            SheetRow("Armor class", String(c.armorClass), detail: "\(c.armor), base \(c.armorBaseAC)"),
            SheetRow("THAC0", String(c.thac0)),
        ]
        if let attacks = c.classLevels.compactMap({ c.classFeatures[$0.className]?.attacksPerRound }).first {
            rows.append(SheetRow("Attacks", attacks))
        }
        return rows
    }

    static let saveNames: [(SavingThrow, String)] = [
        (.paralyzationPoisonDeath, "Paralyzation, poison, death"),
        (.rodStaffWand, "Rod, staff, wand"),
        (.petrificationPolymorph, "Petrification, polymorph"),
        (.breathWeapon, "Breath weapon"),
        (.spell, "Spell"),
    ]

    static func saves(_ c: Character) -> [SheetRow] {
        saveNames.map { SheetRow($0.1, String(c.savingThrows[$0.0])) }
    }

    static func features(_ f: ClassFeatures) -> [SheetRow] {
        var rows: [SheetRow] = []
        if let s = f.specialistAttacks, let attacks = s {
            let order = ["melee", "light_crossbow", "heavy_crossbow", "thrown_dagger", "thrown_dart", "other_missile"]
            let keys = order.filter { attacks[$0] != nil } + attacks.keys.filter { !order.contains($0) }.sorted()
            rows.append(SheetRow("If specialized", keys.map { "\(humanize($0)) \(attacks[$0]!)" }.joined(separator: " · ")))
        }
        for skill in f.rangerStealth ?? [] { rows.append(SheetRow(humanize(skill.name), "\(skill.percent)%")) }
        for skill in f.thiefSkills ?? [] { rows.append(SheetRow(humanize(skill.name), "\(skill.percent)%")) }
        if let b = f.backstabMultiplier { rows.append(SheetRow("Backstab", "×\(b)")) }
        for skill in f.bardSkills ?? [] { rows.append(SheetRow(humanize(skill.name), "\(skill.percent)%")) }
        if let school = f.school {
            let detail = school.opposition == "None" ? nil : "Can't learn \(school.opposition)"
            rows.append(SheetRow("School", school.school == "General" ? school.specialist : "\(school.specialist) (\(school.school))",
                                 detail: detail))
        }
        if let slots = f.wizardSpellSlots, let text = spellSlots(slots) { rows.append(SheetRow("Wizard spells", text)) }
        if let m = f.mythos {
            rows.append(SheetRow("Mythos", m.deity, detail: m.grantedPower))
            if !m.weapons.isEmpty { rows.append(SheetRow("Weapons", m.weapons.joined(separator: ", "))) }
        }
        if let lvl = f.priestCastingLevel, lvl > 0 { rows.append(SheetRow("Casting level", String(lvl))) }
        if let slots = f.priestSpellSlots, let text = spellSlots(slots) { rows.append(SheetRow("Priest spells", text)) }
        if let sp = f.spheres {
            if !sp.major.isEmpty { rows.append(SheetRow("Major spheres", sp.major.joined(separator: ", "))) }
            if !sp.minor.isEmpty { rows.append(SheetRow("Minor spheres", sp.minor.joined(separator: ", "))) }
        }
        return rows
    }

    // MARK: Formatting

    /// "1st 4 · 2nd 3 · 3rd 1"; nil when the character has no slots yet.
    static func spellSlots(_ slots: [Int]) -> String? {
        let parts = slots.enumerated().filter { $0.element > 0 }.map { "\(ordinal($0.offset + 1)) \($0.element)" }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    static func ordinal(_ n: Int) -> String {
        switch n {
        case 1: return "1st"
        case 2: return "2nd"
        case 3: return "3rd"
        default: return "\(n)th"
        }
    }

    static func formatted(_ v: JSONValue, _ format: Format) -> String? {
        guard let n = v.intValue else { return v.stringValue }
        switch format {
        case .signed: return n > 0 ? "+\(n)" : String(n)
        case .plain: return String(n)
        case .percent: return "\(n)%"
        case .pounds: return "\(n) lb"
        case .noneIfZero: return n == 0 ? nil : String(n)
        }
    }

    static func humanize(_ key: String) -> String {
        if key == "find_remove_traps" { return "Find/remove traps" }
        let words = key.replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    static func pad2(_ n: Int) -> String { n < 10 ? "0\(n)" : String(n) }

    static func grouped(_ n: Int) -> String {
        let digits = Array(String(n))
        var out = ""
        for (i, d) in digits.enumerated() {
            if i > 0 && (digits.count - i) % 3 == 0 { out += "," }
            out.append(d)
        }
        return out
    }
}
