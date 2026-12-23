#######################################
# AD&D 2nd Edition                    #
# Random Character Generator:         #
#  Rules engine                       #
#                                     #
# Pure rules functions that read the  #
#  JSON tables in rules/. Nothing     #
#  here prints. Every function that   #
#  rolls takes an rng with randint()  #
#  and choice(), so it works with the #
#  random module or a seeded Dice.    #
#######################################

import json, os

RULES_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'rules')
ABILITIES = ['STR', 'DEX', 'CON', 'INT', 'WIS', 'CHA']
SAVES = ['paralyzation_poison_death', 'rod_staff_wand', 'petrification_polymorph', 'breath_weapon', 'spell']
SCHEMA_VERSION = 1

#--------------------------------------
# Load every rules table once
#--------------------------------------
def _load(name):
    with open(os.path.join(RULES_DIR, name), encoding='utf-8') as f:
        return json.load(f)

ABILITY_TABLES = _load('abilities.json')
GROUPS = _load('class_groups.json')
CLASS_DATA = _load('classes.json')
CLASSES = CLASS_DATA['classes']
COMBINATIONS = CLASS_DATA['combinations']
RACE_DATA = _load('races.json')
RACES = RACE_DATA['races']
EQUIPMENT = _load('equipment.json')
FEATURES = _load('class_features.json')
SPELLS = _load('spells.json')
NONWEAPON = _load('nonweapon_proficiencies.json')

#--------------------------------------
# Seeded dice that Swift (or any
#  language) can reproduce exactly:
#  SplitMix64, with rejection sampling
#  so every result is unbiased
#--------------------------------------
class Dice:
    MASK = (1 << 64) - 1

    def __init__(self, seed):
        self.state = int(seed) & self.MASK

    def next64(self):
        self.state = (self.state + 0x9E3779B97F4A7C15) & self.MASK
        z = self.state
        z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) & self.MASK
        z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & self.MASK
        return z ^ (z >> 31)

    def randint(self, a, b):
        n = b - a + 1
        limit = (1 << 64) - ((1 << 64) % n)
        while True:
            x = self.next64()
            if x < limit:
                return a + x % n

    def choice(self, seq):
        return seq[self.randint(0, len(seq) - 1)]

#--------------------------------------
# Roll dice written as 'NdS'
#--------------------------------------
def roll_dice(rng, notation):
    count, sides = notation.lower().split('d')
    return sum(rng.randint(1, int(sides)) for _ in range(int(count)))

#--------------------------------------
# Small lookups
#--------------------------------------
def components(class_name):
    return COMBINATIONS[class_name]['classes']

def group_of(single_class):
    return CLASSES[single_class]['group']

def has_group(class_name, group):
    return any(group_of(c) == group for c in components(class_name))

def strength_key(strength, exceptional):
    if strength == 18 and exceptional:
        for band in ABILITY_TABLES['exceptional_strength_bands']:
            if exceptional <= band['max']:
                return band['key']
    return str(strength)

#--------------------------------------
# Ability scores: 3d6 in order, re-roll
#  the set if the average is too low
#--------------------------------------
def roll_abilities(rng, locked=None):
    # Locked scores still use up their dice, so locking a score never
    #  changes how the rest of the character is rolled.
    floor = ABILITY_TABLES['rolling']['reroll_if_average_below']
    while True:
        scores = {a: roll_dice(rng, '3d6') for a in ABILITIES}
        scores.update(locked or {})
        if sum(scores.values()) / 6 >= floor:
            return scores

#--------------------------------------
# Races the rolled scores qualify for
#--------------------------------------
def race_allowed(race, scores):
    r = RACES[race]
    if any(scores[a] < v for a, v in r['minimums'].items()):
        return False
    if any(scores[a] > v for a, v in r['maximums'].items()):
        return False
    return True

def allowed_races(scores):
    return [r for r in RACE_DATA['order'] if race_allowed(r, scores)]

def adjust_for_race(scores, race):
    adjusted = dict(scores)
    for a, v in RACES[race]['adjustments'].items():
        adjusted[a] += v
    return adjusted

#--------------------------------------
# Classes the adjusted scores qualify
#  for: every class in a multiclass
#  must meet its own minimums, and the
#  classes must share an alignment
#--------------------------------------
def class_allowed(class_name, race, scores):
    if class_name not in RACES[race]['classes']:
        return False
    for c in components(class_name):
        if any(scores[a] < v for a, v in CLASSES[c]['requirements'].items()):
            return False
    return len(allowed_alignments(class_name, race)) > 0

def allowed_classes(race, scores):
    return [c for c in RACES[race]['classes'] if class_allowed(c, race, scores)]

#--------------------------------------
# Pick a class the way the original
#  generator did: demihumans lean
#  towards the class that suits their
#  best score, humans pick at random
#--------------------------------------
PREFERRED = {'STR': 'Fighter', 'DEX': 'Thief', 'INT': 'Mage', 'WIS': 'Cleric'}

def pick_class(rng, race, scores):
    options = allowed_classes(race, scores)
    if not options:
        return None
    if race != 'Human':
        best = max(ABILITIES, key=lambda a: (scores[a], -ABILITIES.index(a)))
        preferred = PREFERRED.get(best)
        if preferred in options:
            if preferred == 'Cleric' and 'Priest' in options and rng.randint(1, 2) == 2:
                return 'Priest'
            return preferred
    return rng.choice(options)

#--------------------------------------
# Alignment: every class and the race
#  must allow it
#--------------------------------------
def allowed_alignments(class_name, race):
    allowed = list(RACES[race]['alignments'])
    for c in components(class_name):
        allowed = [a for a in allowed if a in CLASSES[c]['alignments']]
    return allowed

#--------------------------------------
# Exceptional strength: warriors with
#  18 STR, unless the race forbids it
#--------------------------------------
def exceptional_strength(rng, class_name, race, strength):
    if strength == 18 and RACES[race]['exceptional_strength'] and has_group(class_name, 'warrior'):
        return rng.randint(1, 100)
    return 0

#--------------------------------------
# Level in each class. A single-class
#  character is capped by the racial
#  limit. A multiclass character splits
#  experience evenly: each class gets
#  the experience the fastest class
#  (among those not capped below the
#  request) needs for the requested
#  level, so no class goes above it.
#--------------------------------------
def level_limit(single_class, race):
    return CLASSES[single_class]['level_limits'].get(race)

def level_for_xp(single_class, xp):
    table = CLASSES[single_class]['xp']
    level = 1
    for i, needed in enumerate(table):
        if i > 0 and needed < table[i - 1]:
            break   # druid table restarts after 16th (hierophants)
        if xp >= needed:
            level = i + 1
    return level

def class_levels(class_name, level, race):
    parts = components(class_name)
    if len(parts) == 1:
        c = parts[0]
        limit = level_limit(c, race)
        lvl = min(level, limit) if limit else level
        return {c: {'level': lvl, 'experience': CLASSES[c]['xp'][lvl - 1], 'racial_limit': limit,
                    'limited_by_race': lvl < level}}
    open_parts = [c for c in parts if not level_limit(c, race) or level_limit(c, race) >= level]
    if open_parts:
        xp_each = min(CLASSES[c]['xp'][level - 1] for c in open_parts)
    else:
        xp_each = max(CLASSES[c]['xp'][level_limit(c, race) - 1] for c in parts)
    result = {}
    for c in parts:
        limit = level_limit(c, race)
        earned = level_for_xp(c, xp_each)
        lvl = min(earned, limit) if limit else earned
        result[c] = {'level': lvl, 'experience': xp_each, 'racial_limit': limit, 'limited_by_race': lvl < earned}
    return result

#--------------------------------------
# Hit points: one die per level up to
#  name level, then a fixed bonus per
#  level with no CON adjustment. CON is
#  added to each die (never below 1);
#  only warriors get more than +2. A
#  multiclass character totals each
#  class and divides by the number of
#  classes, dropping fractions.
#--------------------------------------
def con_hp_adjustment(con, single_class):
    table = 'hit_point_adjustment_warrior' if GROUPS[group_of(single_class)].get('warrior_con_bonus') else 'hit_point_adjustment'
    return ABILITY_TABLES['CON'][table][str(con)]

def class_hit_points(rng, single_class, level, con):
    g = GROUPS[group_of(single_class)]
    adj = con_hp_adjustment(con, single_class)
    total = 0
    for _ in range(min(level, g['hit_dice_max'])):
        total += max(1, rng.randint(1, g['hit_die']) + adj)
    total += max(0, level - g['hit_dice_max']) * g['hp_per_level_after']
    return total

def hit_points(rng, levels, con):
    total = sum(class_hit_points(rng, c, v['level'], con) for c, v in levels.items())
    return max(1, total // len(levels))

#--------------------------------------
# THAC0 and saving throws: the best of
#  each class at its own level
#--------------------------------------
def thac0(levels):
    return min(GROUPS[group_of(c)]['thac0'][v['level'] - 1] for c, v in levels.items())

def saving_throws(levels, race, con):
    saves = {}
    for s in SAVES:
        best = min(GROUPS[group_of(c)]['saving_throws'][s][v['level'] - 1] for c, v in levels.items())
        bonus = max([CLASSES[c].get('save_bonus', 0) for c in levels])
        saves[s] = best - bonus
    race_bonus = RACE_DATA['con_save_bonus_by_con'].get(str(con), 0) if RACES[race]['con_save_bonus'] else 0
    for s in RACES[race]['con_save_bonus']:
        if s in saves:
            saves[s] -= race_bonus
    poison_bonus = race_bonus if 'poison' in RACES[race]['con_save_bonus'] else 0
    return saves, poison_bonus

#--------------------------------------
# Proficiency slots: the best initial
#  slots and the best progression of
#  any of the character's classes
#--------------------------------------
def proficiency_slots(levels, kind):
    initial = max(GROUPS[group_of(c)][kind]['initial'] for c in levels)
    extra = max(v['level'] // GROUPS[group_of(c)][kind]['levels_per_slot'] for c, v in levels.items())
    return initial + extra

#--------------------------------------
# Ability score modifiers for display
#--------------------------------------
def ability_modifiers(scores, exceptional, class_name):
    t = ABILITY_TABLES
    skey = strength_key(scores['STR'], exceptional)
    warrior = has_group(class_name, 'warrior')
    con = str(scores['CON'])
    return {
        'STR': {k: v[skey] for k, v in t['STR'].items()},
        'DEX': {k: v[str(scores['DEX'])] for k, v in t['DEX'].items()},
        'CON': {'hit_point_adjustment': t['CON']['hit_point_adjustment_warrior' if warrior else 'hit_point_adjustment'][con],
                'system_shock': t['CON']['system_shock'][con],
                'resurrection_survival': t['CON']['resurrection_survival'][con]},
        'INT': {k: v[str(scores['INT'])] for k, v in t['INT'].items()},
        'WIS': {k: v[str(scores['WIS'])] for k, v in t['WIS'].items()},
        'CHA': {k: v[str(scores['CHA'])] for k, v in t['CHA'].items()},
    }

#--------------------------------------
# Wizard school and priest mythos
#--------------------------------------
def wizard_school(rng, class_name, race, scores):
    if 'Illusionist' in components(class_name):
        return dict(SPELLS['illusionist'])
    if class_name != 'Wizard':
        return dict(SPELLS['general_mage'])
    options = [s for s in SPELLS['wizard_schools']
               if race in s['races'] and all(scores[a] >= v for a, v in s['requires'].items())]
    if not options:
        return dict(SPELLS['general_mage'])
    s = rng.choice(options)
    return {'specialist': s['specialist'], 'school': s['school'], 'opposition': s['opposition']}

def priest_slots(level, wis):
    key = 'wis_18_plus' if wis >= 18 else 'wis_17' if wis == 17 else 'wis_below_17'
    return SPELLS['priest_slots'][key][level - 1]

#--------------------------------------
# Thief and bard skills: base, race,
#  DEX and armour adjustments, then
#  discretionary points spread at
#  random (the original method)
#--------------------------------------
def _spread_points(rng, skills, order, rules, level):
    points = rules['first_level']
    while points > 0:
        increase = rng.randint(1, rules['first_level_chunk_max'])
        if increase <= points:
            skill = rng.choice(order)
            while skills[skill] > rules['first_level_skill_cap']:
                skill = rng.choice(order)
            skills[skill] += increase
            points -= increase
    points = rules['per_level'] * (level - 1)
    while points > 0:
        skill = rng.choice(order)
        if skills[skill] + 1 >= rules['max']:
            room = [s for s in order if skills[s] + 1 < rules['max']]
            if not room:
                break
            skill = room[0]
        skills[skill] += 1
        points -= 1
    return skills

def _adjusted_thief_base(race, dex, armor):
    ts = FEATURES['thief_skills']
    skills = dict(ts['base'])
    for table in (RACES[race]['thief_skill_adjustments'], ts['dex_adjustments'].get(str(dex), {}),
                  ts['armor_adjustments'].get(armor, {})):
        for k, v in table.items():
            skills[k] += v
    return skills

def thief_skills(rng, race, level, armor, dex):
    ts = FEATURES['thief_skills']
    skills = _adjusted_thief_base(race, dex, armor)
    return _spread_points(rng, skills, ts['order'], ts['discretionary_points'], level)

def bard_skills(rng, race, level, armor, dex):
    bs = FEATURES['bard_skills']
    base = _adjusted_thief_base(race, dex, armor)
    skills = {k: base[k] + bs['base_change_from_thief'][k] for k in bs['order']}
    return _spread_points(rng, skills, bs['order'], bs['discretionary_points'], level)

#--------------------------------------
# Class features for each class
#--------------------------------------
def class_features(rng, class_name, levels, race, scores, armor):
    single = len(levels) == 1
    out = {}
    for c, v in levels.items():
        lvl = v['level']
        f = {}
        if group_of(c) == 'warrior':
            f['attacks_per_round'] = FEATURES['warrior_attacks_per_round'][lvl - 1]
        if c == 'Fighter':
            spec = FEATURES['fighter_specialist_attacks']
            f['specialist_attacks'] = dict(zip(spec['columns'], spec['by_level'][lvl - 1])) if single else None
        if c == 'Paladin':
            f['priest_casting_level'] = SPELLS['paladin']['casting_level'][lvl - 1]
            f['priest_spell_slots'] = SPELLS['paladin']['slots'][lvl - 1]
            f['spheres'] = SPELLS['spheres']['Paladin']
        if c == 'Ranger':
            rs = FEATURES['ranger_stealth']
            f.update(dict(zip(rs['columns'], rs['by_level'][lvl - 1])))
            f['priest_casting_level'] = SPELLS['ranger']['casting_level'][lvl - 1]
            f['priest_spell_slots'] = SPELLS['ranger']['slots'][lvl - 1]
            f['spheres'] = SPELLS['spheres']['Ranger']
        if group_of(c) == 'wizard':
            f['school'] = wizard_school(rng, class_name, race, scores)
            f['wizard_spell_slots'] = SPELLS['wizard_slots'][lvl - 1]
        if c in ('Cleric', 'Druid'):
            f['spheres'] = SPELLS['spheres'][c]
            f['priest_spell_slots'] = priest_slots(lvl, scores['WIS'])
        if c == 'Priest':
            m = rng.choice(SPELLS['mythoi'])
            f['mythos'] = m
            f['spheres'] = {'major': m['major_spheres'], 'minor': m['minor_spheres']}
            f['priest_spell_slots'] = priest_slots(lvl, scores['WIS'])
        if c == 'Thief':
            f['thief_skills'] = thief_skills(rng, race, lvl, armor, scores['DEX'])
            f['backstab_multiplier'] = FEATURES['backstab_multiplier'][lvl - 1]
        if c == 'Bard':
            f['bard_skills'] = bard_skills(rng, race, lvl, armor, scores['DEX'])
            f['wizard_spell_slots'] = SPELLS['bard_slots'][lvl - 1]
        out[c] = f
    return out

#--------------------------------------
# Choose a character's race and class,
#  re-rolling the ability scores until
#  any requested race and class fit
#--------------------------------------
class RulesError(ValueError):
    pass

def choose_race_and_class(rng, race_request=None, class_request=None, max_tries=100000, locked_scores=None):
    if race_request and race_request not in RACES:
        raise RulesError('Race ' + race_request + ' is not a valid option.')
    if class_request and class_request not in COMBINATIONS:
        raise RulesError('Class ' + class_request + ' is not a valid option.')
    if race_request and class_request and class_request not in RACES[race_request]['classes']:
        raise RulesError(race_request + ' ' + class_request + ' is not a valid option.')
    if class_request and not race_request and not any(class_request in r['classes'] for r in RACES.values()):
        raise RulesError('Class ' + class_request + ' is not available to any race.')
    for _ in range(max_tries):
        rolled = roll_abilities(rng, locked_scores)
        races = allowed_races(rolled)
        if race_request:
            if race_request not in races:
                continue
            race = race_request
        else:
            race = rng.choice(races)
        scores = adjust_for_race(rolled, race)
        if class_request:
            if not class_allowed(class_request, race, scores):
                continue
            return rolled, race, scores, class_request
        my_class = pick_class(rng, race, scores)
        if my_class:
            return rolled, race, scores, my_class
    raise RulesError('Could not roll a character that meets the request.')

#--------------------------------------
# Field locks: keep a rolled score,
#  the gender or the name, and roll
#  the rest. Returns the locks in a
#  fixed shape (empty parts left out)
#--------------------------------------
def check_locks(locks):
    if not locks:
        return {}
    unknown = sorted(set(locks) - {'abilities', 'gender', 'name'})
    if unknown:
        raise RulesError('Unknown lock ' + unknown[0] + '.')
    out = {}
    abilities = locks.get('abilities') or {}
    for a in abilities:
        if a not in ABILITIES:
            raise RulesError('Unknown ability ' + str(a) + '.')
    for a in ABILITIES:
        if a in abilities:
            v = abilities[a]
            if isinstance(v, bool) or not isinstance(v, int) or not 3 <= v <= 18:
                raise RulesError('Locked ' + a + ' must be 3 to 18.')
    if abilities:
        out['abilities'] = {a: abilities[a] for a in ABILITIES if a in abilities}
        free = len(ABILITIES) - len(abilities)
        best = sum(abilities.values()) + 18 * free
        if best / 6 < ABILITY_TABLES['rolling']['reroll_if_average_below']:
            raise RulesError('Locked scores are too low to reach the minimum average.')
    if locks.get('gender') is not None:
        if locks['gender'] not in ('Male', 'Female'):
            raise RulesError('Locked gender must be Male or Female.')
        out['gender'] = locks['gender']
    if locks.get('name') is not None:
        name = str(locks['name']).strip()
        if not name:
            raise RulesError('Locked name can\'t be empty.')
        out['name'] = name
    return out

#--------------------------------------
# Generate one complete character as
#  plain data (the JSON corpus format)
#--------------------------------------
def generate_character(seed, level=1, race=None, class_name=None, names=None, locks=None):
    if not 1 <= level <= 20:
        raise RulesError('Character level can only be 1-20')
    locks = check_locks(locks)
    rng = Dice(seed)
    rolled, race, scores, class_name = choose_race_and_class(rng, race, class_name,
                                                             locked_scores=locks.get('abilities'))
    scores['STR'] = min(scores['STR'], 18)
    exceptional = exceptional_strength(rng, class_name, race, scores['STR'])
    # Gender and name dice are drawn even when locked, as with scores
    gender = rng.choice(['Male', 'Female'])
    gender = locks.get('gender', gender)
    if names is None:
        names = load_names()
    name = rng.choice(names[gender])
    name = locks.get('name', name)
    r = RACES[race]
    height = r['height'][gender] + roll_dice(rng, r['height']['dice'])
    weight = r['weight'][gender] + roll_dice(rng, r['weight']['dice'])
    levels = class_levels(class_name, level, race)
    age = r['age']['base'] + level + roll_dice(rng, r['age']['dice'])
    alignment = rng.choice(allowed_alignments(class_name, race))
    hp = hit_points(rng, levels, scores['CON'])
    armor = rng.choice(COMBINATIONS[class_name]['armor'])
    mods = ability_modifiers(scores, exceptional, class_name)
    armor_ac = EQUIPMENT['armor_ac'][armor]
    saves, poison_bonus = saving_throws(levels, race, scores['CON'])
    features = class_features(rng, class_name, levels, race, scores, armor)
    return {
        'schema': SCHEMA_VERSION,
        'seed': seed,
        'request': dict({'level': level}, **({'locks': locks} if locks else {})),
        'name': name,
        'gender': gender,
        'race': race,
        'class': class_name,
        'levels': {c: v['level'] for c, v in levels.items()},
        'experience': {c: v['experience'] for c, v in levels.items()},
        'limited_by_race': [c for c, v in levels.items() if v['limited_by_race']],
        'alignment': alignment,
        'height_inches': height,
        'weight_pounds': weight,
        'age': age,
        'rolled_abilities': rolled,
        'abilities': scores,
        'exceptional_strength': exceptional,
        'ability_modifiers': mods,
        'hit_points': hp,
        'thac0': thac0(levels),
        'armor': armor,
        'armor_base_ac': armor_ac,
        'armor_class': armor_ac + mods['DEX']['defensive_adjustment'],
        'saving_throws': saves,
        'poison_save_bonus': poison_bonus,
        'weapon_proficiency_slots': proficiency_slots(levels, 'weapon_proficiencies'),
        'nonweapon_proficiency_slots': proficiency_slots(levels, 'nonweapon_proficiencies'),
        'special_abilities': r['special_abilities'],
        'class_features': features,
    }

#--------------------------------------
# Name lists (one name per line)
#--------------------------------------
def load_names(directory=None):
    directory = directory or os.path.dirname(os.path.abspath(__file__))
    names = {}
    for gender, filename in (('Male', 'male_names.txt'), ('Female', 'female_names.txt')):
        with open(os.path.join(directory, filename), encoding='utf-8-sig') as f:
            names[gender] = [n.strip() for n in f if n.strip()]
    return names
