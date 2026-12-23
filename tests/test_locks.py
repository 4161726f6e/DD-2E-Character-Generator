"""Field locks: keep some of a character and roll the rest."""
import pytest
import rules_engine as e


def gen(seed, level=1, race=None, cls=None, locks=None):
    return e.generate_character(seed, level, race, cls, locks=locks)


def test_no_locks_changes_nothing():
    for seed in range(50):
        assert gen(seed, 5) == gen(seed, 5, locks={}) == gen(seed, 5, locks={'abilities': {}})


def test_locked_scores_are_kept_before_racial_adjustment():
    for seed in range(200):
        c = gen(seed, 3, locks={'abilities': {'STR': 17, 'CHA': 6}})
        assert c['rolled_abilities']['STR'] == 17
        assert c['rolled_abilities']['CHA'] == 6
        assert c['request'] == {'level': 3, 'locks': {'abilities': {'STR': 17, 'CHA': 6}}}


def test_locking_a_rolled_score_mostly_rebuilds_the_same_character():
    # Locked dice are still drawn, so locking a score at the value it rolled gives the
    # same character, unless the lock lets an earlier, re-rolled set through.
    same = 0
    for seed in range(300):
        free = gen(seed, 1, 'Human', 'Fighter')
        locks = {'abilities': {'WIS': free['rolled_abilities']['WIS']}}
        same += gen(seed, 1, 'Human', 'Fighter', locks) == dict(free, request={'level': 1, 'locks': locks})
    assert same >= 240


def test_gender_and_name_locks():
    for seed in range(100):
        c = gen(seed, 1, locks={'gender': 'Female', 'name': 'Ada'})
        assert (c['gender'], c['name']) == ('Female', 'Ada')
    names = e.load_names()
    assert all(gen(s, 1, locks={'gender': 'Male'})['name'] in names['Male'] for s in range(100))


def test_locks_keep_every_other_rule():
    for seed in range(300):
        c = gen(seed, 9, None, 'Paladin', {'abilities': {'CHA': 18, 'STR': 13}})
        assert c['abilities']['CHA'] >= 17 and c['rolled_abilities']['STR'] == 13


@pytest.mark.parametrize('locks, message', [
    ({'abilities': {'STR': 19}}, 'Locked STR must be 3 to 18.'),
    ({'abilities': {'STR': 2}}, 'Locked STR must be 3 to 18.'),
    ({'abilities': {'LUCK': 10}}, 'Unknown ability LUCK.'),
    ({'abilities': {a: 3 for a in e.ABILITIES}}, 'Locked scores are too low to reach the minimum average.'),
    ({'gender': 'Other'}, 'Locked gender must be Male or Female.'),
    ({'name': '  '}, "Locked name can't be empty."),
    ({'race': 'Elf'}, 'Unknown lock race.'),
])
def test_bad_locks_are_refused(locks, message):
    with pytest.raises(e.RulesError) as err:
        gen(1, 1, locks=locks)
    assert str(err.value) == message


def test_impossible_locks_with_a_class_are_refused():
    with pytest.raises(e.RulesError):
        e.generate_character(1, 1, None, 'Paladin', locks={'abilities': {'CHA': 10}})
