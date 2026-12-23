"""Rules the original script got wrong, plus checks over thousands of seeds."""
import random
import pytest
import rules_engine as e


class Fixed:
    """An rng that always rolls the same face: 'max', 'min' or a number."""
    def __init__(self, face):
        self.face = face
    def randint(self, a, b):
        return b if self.face == 'max' else a if self.face == 'min' else self.face
    def choice(self, seq):
        return seq[0]


def gen(seed, level, race=None, cls=None):
    return e.generate_character(seed, level, race, cls)


# ---- dice ----------------------------------------------------------------

def test_splitmix64_reference_values():
    d = e.Dice(0)
    assert [d.next64() for _ in range(3)] == [0xE220A8397B1DCDAF, 0x6E789E6AA1B965F4, 0x06C45D188009454F]

def test_dice_stay_in_range_and_cover_it():
    d = e.Dice(12345)
    rolls = [d.randint(1, 6) for _ in range(6000)]
    assert set(rolls) == {1, 2, 3, 4, 5, 6}

def test_same_seed_same_character():
    assert gen(99, 7) == gen(99, 7)
    assert gen(99, 7) != gen(100, 7)


# ---- review bugs ---------------------------------------------------------

def test_priest_uses_priest_dice_and_thac0():
    levels = e.class_levels('Priest', 10, 'Human')
    assert e.thac0(levels) == 14
    assert e.class_hit_points(Fixed('max'), 'Priest', 10, 10) == 9 * 8 + 2
    saves, _ = e.saving_throws(levels, 'Human', 10)
    assert saves['paralyzation_poison_death'] == 6

def test_hit_dice_stop_at_name_level():
    assert e.class_hit_points(Fixed('max'), 'Fighter', 20, 10) == 9 * 10 + 11 * 3
    assert e.class_hit_points(Fixed('min'), 'Fighter', 20, 10) == 9 * 1 + 11 * 3
    assert e.class_hit_points(Fixed('max'), 'Mage', 20, 10) == 10 * 4 + 10 * 1
    assert e.class_hit_points(Fixed('max'), 'Thief', 20, 10) == 10 * 6 + 10 * 2

def test_constitution_adds_to_each_die_but_not_after_name_level():
    assert e.class_hit_points(Fixed('max'), 'Fighter', 12, 18) == 9 * (10 + 4) + 3 * 3
    assert e.class_hit_points(Fixed('max'), 'Mage', 3, 18) == 3 * (4 + 2)     # non-warriors stop at +2
    assert e.class_hit_points(Fixed('min'), 'Mage', 3, 3) == 3 * 1             # never below 1 per die

def test_multiclass_hit_points_are_divided():
    levels = e.class_levels('Fighter/Mage', 10, 'Elf')
    assert {c: v['level'] for c, v in levels.items()} == {'Fighter': 9, 'Mage': 10}
    assert e.hit_points(Fixed('max'), levels, 10) == (9 * 10 + 10 * 4) // 2

def test_multiclass_uses_best_thac0_and_saves():
    levels = e.class_levels('Fighter/Mage', 10, 'Elf')
    assert e.thac0(levels) == 12                       # fighter 9
    saves, _ = e.saving_throws(levels, 'Elf', 10)
    assert saves['spell'] == 10                        # wizard 10 beats fighter 9 (11)
    assert saves['paralyzation_poison_death'] == 8     # fighter 9 beats wizard 10 (13)

def test_multiclass_experience_is_split():
    levels = e.class_levels('Fighter/Mage', 10, 'Elf')
    assert levels['Fighter']['experience'] == levels['Mage']['experience'] == 250000

def test_racial_level_limits_apply():
    assert e.class_levels('Fighter', 20, 'Dwarf')['Fighter']['level'] == 15
    assert e.class_levels('Fighter', 20, 'Human')['Fighter']['level'] == 20
    levels = e.class_levels('Fighter/Mage/Druid', 20, 'Half-Elf')
    assert {c: v['level'] for c, v in levels.items()} == {'Fighter': 14, 'Mage': 12, 'Druid': 9}

def test_poison_save_bonus_for_dwarves_and_halflings_only():
    lv = e.class_levels('Fighter', 1, 'Dwarf')
    assert e.saving_throws(lv, 'Dwarf', 15)[1] == 4
    assert e.saving_throws(e.class_levels('Thief', 1, 'Halfling'), 'Halfling', 12)[1] == 3
    assert e.saving_throws(e.class_levels('Thief', 1, 'Gnome'), 'Gnome', 12)[1] == 0
    saves, _ = e.saving_throws(lv, 'Dwarf', 15)
    assert saves['rod_staff_wand'] == 16 - 4 and saves['spell'] == 17 - 4 and saves['breath_weapon'] == 17

def test_exceptional_strength_for_multiclass_fighters():
    assert e.exceptional_strength(Fixed(42), 'Fighter/Mage', 'Elf', 18) == 42
    assert e.exceptional_strength(Fixed(42), 'Cleric/Ranger', 'Half-Elf', 18) == 42
    assert e.exceptional_strength(Fixed(42), 'Fighter/Thief', 'Halfling', 18) == 0
    assert e.exceptional_strength(Fixed(42), 'Mage', 'Human', 18) == 0
    assert e.exceptional_strength(Fixed(42), 'Fighter', 'Human', 17) == 0

def test_only_single_class_fighters_specialize():
    for seed in range(20):
        c = gen(seed, 9, 'Elf', 'Fighter/Mage')
        assert c['class_features']['Fighter']['specialist_attacks'] is None
        c = gen(seed, 9, 'Human', 'Fighter')
        assert c['class_features']['Fighter']['specialist_attacks'] is not None

def test_proficiency_slots():
    def slots(cls, level, race, kind):
        return e.proficiency_slots(e.class_levels(cls, level, race), kind)
    assert slots('Fighter/Mage', 3, 'Elf', 'weapon_proficiencies') == 5
    assert slots('Fighter', 1, 'Human', 'weapon_proficiencies') == 4
    assert slots('Thief', 4, 'Human', 'weapon_proficiencies') == 3
    assert slots('Mage', 6, 'Human', 'weapon_proficiencies') == 2
    assert slots('Thief', 8, 'Human', 'nonweapon_proficiencies') == 5
    assert slots('Fighter/Mage', 3, 'Elf', 'nonweapon_proficiencies') == 5

def test_a_plain_mage_never_gets_a_specialist_school():
    for seed in range(50):
        c = gen(seed, 5, None, 'Mage')
        assert c['class_features']['Mage']['school']['specialist'] == 'Mage'

def test_class_alignments():
    for seed in range(30):
        assert gen(seed, 1, None, 'Druid')['alignment'] == 'TN'
        assert gen(seed, 1, None, 'Paladin')['alignment'] == 'LG'
        assert gen(seed, 1, None, 'Thief')['alignment'] != 'LG'

def test_armor_class_includes_dexterity():
    for seed in range(30):
        c = gen(seed, 1)
        assert c['armor_class'] == c['armor_base_ac'] + c['ability_modifiers']['DEX']['defensive_adjustment']

def test_bad_requests_are_refused():
    with pytest.raises(e.RulesError):
        gen(1, 1, 'Dwarf', 'Mage')
    with pytest.raises(e.RulesError):
        gen(1, 1, 'Orc', None)
    with pytest.raises(e.RulesError):
        gen(1, 21)


# ---- checks over many random characters ---------------------------------

def _requests(n):
    r = random.Random(2026)
    races = [None] + list(e.RACES)
    classes = [None] + list(e.COMBINATIONS)
    out = []
    while len(out) < n:
        race, cls = r.choice(races), r.choice(classes)
        if race and cls and cls not in e.RACES[race]['classes']:
            continue
        out.append((r.randrange(2**32), r.randint(1, 20), race, cls))
    return out

@pytest.mark.parametrize('seed,level,race,cls', _requests(3000))
def test_every_character_obeys_the_rules(seed, level, race, cls):
    c = gen(seed, level, race, cls)
    if race:
        assert c['race'] == race
    if cls:
        assert c['class'] == cls
    r = e.RACES[c['race']]
    assert e.race_allowed(c['race'], c['rolled_abilities'])
    assert c['class'] in r['classes']
    assert c['alignment'] in e.allowed_alignments(c['class'], c['race'])
    for part, lvl in c['levels'].items():
        assert 1 <= lvl <= level
        limit = e.level_limit(part, c['race'])
        assert limit is None or lvl <= limit
        for a, v in e.CLASSES[part]['requirements'].items():
            assert c['abilities'][a] >= v
        assert c['experience'][part] >= e.CLASSES[part]['xp'][lvl - 1]
    assert c['thac0'] == min(e.GROUPS[e.group_of(p)]['thac0'][l - 1] for p, l in c['levels'].items())
    # hit points inside what the dice allow
    con = c['abilities']['CON']
    hi = sum(e.class_hit_points(Fixed('max'), p, l, con) for p, l in c['levels'].items()) // len(c['levels'])
    lo = sum(e.class_hit_points(Fixed('min'), p, l, con) for p, l in c['levels'].items()) // len(c['levels'])
    assert max(1, lo) <= c['hit_points'] <= hi
    assert c['abilities']['STR'] <= 18
    if c['exceptional_strength']:
        assert c['abilities']['STR'] == 18 and e.has_group(c['class'], 'warrior') and c['race'] != 'Halfling'
