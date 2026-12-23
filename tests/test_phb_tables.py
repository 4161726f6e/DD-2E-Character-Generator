"""Pin the JSON tables to Player's Handbook values typed in here by hand,
so a bad edit to rules/*.json fails a test instead of shipping."""
import pytest
import rules_engine as e

G, C, A = e.GROUPS, e.CLASSES, e.ABILITY_TABLES

@pytest.mark.parametrize('group,die,max_dice,after', [
    ('warrior', 10, 9, 3), ('priest', 8, 9, 2), ('rogue', 6, 10, 2), ('wizard', 4, 10, 1)])
def test_hit_dice_and_name_level(group, die, max_dice, after):
    g = G[group]
    assert (g['hit_die'], g['hit_dice_max'], g['hp_per_level_after']) == (die, max_dice, after)

@pytest.mark.parametrize('group,level,thac0', [
    ('warrior', 1, 20), ('warrior', 10, 11), ('warrior', 20, 1),
    ('priest', 1, 20), ('priest', 10, 14), ('priest', 20, 8),
    ('rogue', 1, 20), ('rogue', 10, 16), ('rogue', 20, 11),
    ('wizard', 1, 20), ('wizard', 10, 17), ('wizard', 20, 14)])
def test_thac0(group, level, thac0):
    assert G[group]['thac0'][level - 1] == thac0

# PHB Table 60: paralyzation/poison/death, rod/staff/wand, petrification/polymorph, breath, spell
@pytest.mark.parametrize('group,level,saves', [
    ('warrior', 1, [14, 16, 15, 17, 17]), ('warrior', 9, [8, 10, 9, 9, 11]), ('warrior', 17, [3, 5, 4, 4, 6]),
    ('priest', 1, [10, 14, 13, 16, 15]), ('priest', 10, [6, 10, 9, 12, 11]), ('priest', 19, [2, 6, 5, 8, 7]),
    ('rogue', 1, [13, 14, 12, 16, 15]), ('rogue', 9, [11, 10, 10, 14, 11]), ('rogue', 17, [9, 6, 8, 12, 7]),
    ('wizard', 1, [14, 11, 13, 15, 12]), ('wizard', 11, [11, 7, 9, 11, 8]), ('wizard', 16, [10, 5, 7, 9, 6])])
def test_saving_throws(group, level, saves):
    assert [G[group]['saving_throws'][s][level - 1] for s in e.SAVES] == saves

@pytest.mark.parametrize('cls,level,xp', [
    ('Fighter', 9, 250000), ('Paladin', 9, 300000), ('Ranger', 2, 2250), ('Mage', 10, 250000),
    ('Cleric', 9, 225000), ('Priest', 9, 225000), ('Druid', 10, 125000), ('Thief', 10, 160000), ('Bard', 10, 160000)])
def test_experience(cls, level, xp):
    assert C[cls]['xp'][level - 1] == xp

@pytest.mark.parametrize('cls,race,limit', [
    ('Fighter', 'Dwarf', 15), ('Fighter', 'Elf', 12), ('Fighter', 'Gnome', 11), ('Fighter', 'Half-Elf', 14), ('Fighter', 'Halfling', 9),
    ('Cleric', 'Dwarf', 10), ('Cleric', 'Halfling', 8), ('Mage', 'Elf', 15), ('Mage', 'Half-Elf', 12), ('Illusionist', 'Gnome', 15),
    ('Ranger', 'Half-Elf', 16), ('Druid', 'Half-Elf', 9), ('Thief', 'Halfling', 15), ('Thief', 'Gnome', 13),
    ('Fighter', 'Human', None), ('Bard', 'Half-Elf', None)])
def test_racial_level_limits(cls, race, limit):
    assert e.level_limit(cls, race) == limit

@pytest.mark.parametrize('group,weapon,nonweapon', [
    ('warrior', (4, 3), (3, 3)), ('priest', (2, 4), (4, 3)), ('rogue', (2, 4), (3, 4)), ('wizard', (1, 6), (4, 3))])
def test_proficiency_progression(group, weapon, nonweapon):
    g = G[group]
    assert (g['weapon_proficiencies']['initial'], g['weapon_proficiencies']['levels_per_slot']) == weapon
    assert (g['nonweapon_proficiencies']['initial'], g['nonweapon_proficiencies']['levels_per_slot']) == nonweapon

def test_constitution_hit_points():
    assert [A['CON']['hit_point_adjustment'][str(s)] for s in (3, 6, 14, 15, 16, 17, 18, 19)] == [-2, -1, 0, 1, 2, 2, 2, 2]
    assert [A['CON']['hit_point_adjustment_warrior'][str(s)] for s in (16, 17, 18, 19)] == [2, 3, 4, 5]

def test_intelligence_languages():
    assert [A['INT']['languages'][str(s)] for s in (1, 2, 8, 9, 11, 12, 16, 18, 19)] == [0, 1, 1, 2, 2, 3, 5, 7, 8]

def test_scores_of_19_are_covered():
    for ability, column in [('DEX', 'defensive_adjustment'), ('CON', 'system_shock'), ('INT', 'max_spell_level')]:
        assert '19' in A[ability][column]

def test_exceptional_strength():
    assert A['STR']['damage_adjustment']['18/00'] == 6
    assert A['STR']['hit_probability']['18/91-99'] == 2

def test_con_save_bonus():
    b = e.RACE_DATA['con_save_bonus_by_con']
    assert [b.get(str(c), 0) for c in (3, 4, 7, 11, 14, 18)] == [0, 1, 2, 3, 4, 5]
    assert set(e.RACES['Dwarf']['con_save_bonus']) == {'rod_staff_wand', 'spell', 'poison'}
    assert set(e.RACES['Halfling']['con_save_bonus']) == {'rod_staff_wand', 'spell', 'poison'}
    assert set(e.RACES['Gnome']['con_save_bonus']) == {'rod_staff_wand', 'spell'}

def test_every_table_is_full_length():
    for g in G.values():
        if isinstance(g, dict):
            assert len(g['thac0']) == 20
            assert all(len(v) == 20 for v in g['saving_throws'].values())
    assert all(len(c['xp']) == 20 for c in C.values())

def test_weapon_names():
    assert 'Spetum' in e.EQUIPMENT['weapon_lists']['all']
    assert 'Septum' not in e.EQUIPMENT['weapon_lists']['all']
