"""Share codes: the codes in tests/corpus/share_codes.json must encode, decode and
rebuild the same characters here as in the Swift package."""
import json, os, random, subprocess, sys
import pytest

import rules_engine
import share_codes as sc

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
VECTORS = json.load(open(os.path.join(HERE, 'corpus', 'share_codes.json'), encoding='utf-8'))
NAMES = rules_engine.load_names()


def test_vectors_match_these_rules():
    # If this fails, the rules or name lists changed: run python3 tests/make_share_codes.py
    assert VECTORS['rules_fingerprint'] == sc.rules_fingerprint(NAMES)
    assert VECTORS['format_version'] == sc.FORMAT_VERSION


@pytest.mark.parametrize('entry', VECTORS['valid'], ids=lambda e: e['code'])
def test_valid_codes(entry):
    req = entry['request']
    code = sc.encode_share_code(req['seed'], req['level'], req.get('race'), req.get('class'), req.get('locks'), NAMES)
    assert code == entry['code']
    back = sc.decode_share_code(code, NAMES)
    assert back['rules_match']
    assert (back['seed'], back['level'], back['race'], back['class_name']) == \
        (req['seed'], req['level'], req.get('race'), req.get('class'))
    assert back['locks'] == rules_engine.check_locks(req.get('locks'))
    char, match = sc.character_from_code(code, NAMES)
    assert match
    assert {k: char[k] for k in entry['character']} == entry['character']


@pytest.mark.parametrize('entry', VECTORS['invalid'], ids=lambda e: e['error'] + ':' + e['code'])
def test_invalid_codes(entry):
    with pytest.raises(sc.ShareCodeError) as err:
        sc.decode_share_code(entry['code'], NAMES)
    assert err.value.kind == entry['error']


@pytest.mark.parametrize('entry', VECTORS['pasted'], ids=lambda e: repr(e['text']))
def test_codes_found_in_pasted_text(entry):
    assert sc.decode_share_code(entry['text'], NAMES) == sc.decode_share_code(entry['code'], NAMES)


def test_code_from_other_rules_still_decodes_with_a_warning():
    back = sc.decode_share_code(VECTORS['other_rules']['code'], NAMES)
    assert not back['rules_match']
    assert back['seed'] == 4242 and back['race'] == 'Elf'


def test_round_trip_on_random_requests():
    rnd = random.Random(5)
    races = rules_engine.RACE_DATA['order']
    for _ in range(2000):
        race = rnd.choice(races + [None])
        classes = rules_engine.RACES[race]['classes'] if race else list(rules_engine.COMBINATIONS)
        cls = rnd.choice(classes + [None])
        locks = {}
        if rnd.random() < 0.5:
            locks['abilities'] = {a: rnd.randint(9, 18) for a in rules_engine.ABILITIES if rnd.random() < 0.4}
            if not locks['abilities']:
                del locks['abilities']
        if rnd.random() < 0.3:
            locks['gender'] = rnd.choice(['Male', 'Female'])
            locks['name'] = rnd.choice(NAMES[locks['gender']])
        req = (rnd.getrandbits(rnd.choice([16, 40, 64])), rnd.randint(1, 20), race, cls, locks or None)
        code = sc.encode_share_code(*req, names=NAMES)
        back = sc.decode_share_code(code, NAMES)
        assert (back['seed'], back['level'], back['race'], back['class_name'], back['locks'] or None) == \
            req[:4] + (rules_engine.check_locks(locks) or None,)


def test_every_single_character_change_is_caught_or_harmless():
    # The check byte catches all but about 1 in 256 typos; count how many slip through
    code = VECTORS['valid'][4]['code']
    body = sc.clean_code(code)
    slipped = 0
    tried = 0
    for i in range(1, len(body)):
        for ch in sc.ALPHABET:
            if ch == body[i]:
                continue
            tried += 1
            try:
                sc.decode_share_code(body[:i] + ch + body[i + 1:], NAMES)
                slipped += 1
            except sc.ShareCodeError:
                pass
    assert slipped / tried < 0.02


def test_ids_are_unique_within_each_list():
    for items in (rules_engine.RACE_DATA['order'], list(rules_engine.COMBINATIONS), NAMES['Male'], NAMES['Female']):
        assert len({sc.text_id(x) for x in items}) == len(items)


def test_fingerprint_ignores_line_endings(tmp_path):
    rules_dir = tmp_path / 'rules'
    rules_dir.mkdir()
    for name in sc.RULES_FILES:
        data = open(os.path.join(rules_engine.RULES_DIR, name), 'rb').read()
        (rules_dir / name).write_bytes(data.replace(b'\n', b'\r\n'))
    assert sc.rules_fingerprint(NAMES, str(rules_dir)) == sc.rules_fingerprint(NAMES)


def test_bad_requests_are_refused():
    with pytest.raises(sc.ShareCodeError):
        sc.encode_share_code(-1)
    with pytest.raises(sc.ShareCodeError):
        sc.encode_share_code(2 ** 64)
    with pytest.raises(sc.ShareCodeError):
        sc.encode_share_code(1, 21)
    with pytest.raises(sc.ShareCodeError):
        sc.encode_share_code(1, 1, 'Orc')


def run_cli(args, cwd):
    return subprocess.run([sys.executable, os.path.join(REPO, '2E_character_generator.py')] + args,
                          cwd=cwd, capture_output=True, text=True, timeout=120)


def test_cli_prints_a_code_that_rebuilds_the_character(tmp_path):
    out = run_cli(['-o', 'con', '-s', '42', '-l', '9', '-r', 'Elf'], tmp_path)
    assert out.returncode == 0, out.stderr
    code = out.stdout.split('Share code: ')[1].split()[0]
    again = run_cli(['-o', 'con', '-k', code], tmp_path)
    assert again.returncode == 0, again.stderr
    assert again.stdout == out.stdout


def test_cli_rebuilds_a_vector_code_with_locks(tmp_path):
    entry = VECTORS['valid'][-1]
    out = run_cli(['-o', 'json', '-k', entry['code']], tmp_path)
    assert out.returncode == 0, out.stderr
    char = json.loads(out.stdout)
    assert char['name'] == entry['character']['name'] and char['hit_points'] == entry['character']['hit_points']


def test_cli_refuses_a_bad_code(tmp_path):
    out = run_cli(['-o', 'con', '-k', VECTORS['invalid'][3]['code']], tmp_path)
    assert out.returncode == 2
    assert 'typo' in out.stdout
