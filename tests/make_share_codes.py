"""Build tests/corpus/share_codes.json: share codes that Python and Swift must agree on.

Each valid entry holds a request, its code and the character the code rebuilds.
Each invalid entry holds a code and the kind of error both engines must report.
Re-run this whenever rules/*.json or the name lists change (the rules fingerprint
inside every code changes with them), and review the diff:

    python3 tests/make_share_codes.py
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import rules_engine
import share_codes as sc

OUT = os.path.join(HERE, 'corpus', 'share_codes.json')

# What a test compares after rebuilding a character from its code
SUMMARY_KEYS = ['seed', 'name', 'gender', 'race', 'class', 'levels', 'alignment', 'abilities',
                'rolled_abilities', 'exceptional_strength', 'hit_points', 'armor_class', 'thac0']


def valid_requests(names):
    female, male = names['Female'], names['Male']
    return [
        {'seed': 0, 'level': 1},
        {'seed': 1, 'level': 20},
        {'seed': 127, 'level': 5},                                   # one-byte seed
        {'seed': 128, 'level': 5},                                   # two-byte seed
        {'seed': 4242, 'level': 10, 'race': 'Elf', 'class': 'Fighter/Mage'},
        {'seed': 2 ** 32 - 1, 'level': 3, 'class': 'Paladin'},
        {'seed': 2 ** 40 - 1, 'level': 12, 'race': 'Dwarf'},        # the largest seed the app draws
        {'seed': 2 ** 64 - 1, 'level': 9, 'race': 'Gnome', 'class': 'Illusionist/Thief'},
        {'seed': 77, 'level': 7, 'race': 'Half-Elf', 'class': 'Fighter/Mage/Cleric'},
        {'seed': 900, 'level': 1, 'locks': {'abilities': {'STR': 17}}},
        {'seed': 901, 'level': 4, 'locks': {'abilities': {'STR': 18, 'DEX': 3, 'CON': 14,
                                                          'INT': 9, 'WIS': 12, 'CHA': 16}}},
        {'seed': 902, 'level': 8, 'race': 'Human', 'class': 'Ranger',
         'locks': {'abilities': {'STR': 15, 'DEX': 14, 'CON': 15, 'WIS': 15}}},
        {'seed': 903, 'level': 2, 'locks': {'gender': 'Female'}},
        {'seed': 904, 'level': 2, 'locks': {'gender': 'Male', 'name': male[0]}},
        {'seed': 905, 'level': 6, 'locks': {'gender': 'Female', 'name': female[-1]}},
        {'seed': 906, 'level': 6, 'locks': {'name': female[10]}},     # a name lock without the gender
        {'seed': 907, 'level': 11, 'race': 'Halfling', 'class': 'Thief',
         'locks': {'abilities': {'DEX': 18, 'CHA': 5}, 'gender': 'Male', 'name': 'Ötzi Bramblefoot'}},
        {'seed': 908, 'level': 1, 'locks': {'name': '佐藤 花子'}},       # a name in another script
        {'seed': 123456789012, 'level': 15, 'race': 'Half-Orc', 'class': 'Fighter/Cleric'},
        {'seed': 31337, 'level': 20, 'class': 'Fighter/Mage/Druid',
         'locks': {'abilities': {'WIS': 13, 'INT': 13}, 'gender': 'Female', 'name': female[100]}},
    ]


def raw_code(body):
    """Wrap raw bytes (without the check byte) as a code with a correct check."""
    data = bytes(body) + bytes([sc.fnv1a32(bytes(body)) & 0xFF])
    text = sc.to_base32(data)
    return sc.PREFIX + '-'.join(text[i:i + 4] for i in range(0, len(text), 4))


def invalid_codes(fp, good):
    hi, lo = fp >> 8, fp & 0xFF
    one_typo = good[:-3] + ('X' if good[-3] != 'X' else 'Y') + good[-2:]
    return [
        {'code': '', 'error': 'not_a_code'},
        {'code': 'hello there', 'error': 'not_a_code'},
        {'code': '2E-UUUU', 'error': 'not_a_code'},                   # U is not in the alphabet
        {'code': one_typo, 'error': 'typo'},
        {'code': good[:-2], 'error': 'typo'},                       # a character missing
        {'code': good + 'Q', 'error': 'typo'},                      # a character added
        {'code': raw_code([1, hi, lo]), 'error': 'cut_short'},
        {'code': raw_code([2, hi, lo, 1, 5]), 'error': 'newer_version'},
        {'code': raw_code([1, hi, lo, 0, 5]), 'error': 'bad_value'},  # level 0
        {'code': raw_code([1, hi, lo, 21, 5]), 'error': 'bad_value'},  # level 21
        {'code': raw_code([1, hi, lo, 0x21, 5, 0, 0]), 'error': 'unknown_name'},  # race id 0 names no race
        {'code': raw_code([1, hi, lo, 1, 5, 9]), 'error': 'bad_value'},  # extra byte
        {'code': raw_code([1, hi, lo, 0x81, 5, 0]), 'error': 'bad_value'},  # lock list with nothing in it
        {'code': raw_code([1, hi, lo, 0x81, 5, 0x40, 2]), 'error': 'bad_value'},  # gender 2
        {'code': raw_code([1, hi, lo, 0x81, 5, 0x80, 0, 0, 0]), 'error': 'unknown_name'},
        {'code': raw_code([1, hi, lo, 0x81, 5, 0x80, 2, 2, 0xC3, 0x28]), 'error': 'bad_value'},  # broken UTF-8
        {'code': raw_code([1, hi, lo, 0x81, 5, 0x3F, 0, 0, 0]), 'error': 'bad_value'},  # all six scores 3
        {'code': raw_code([1, hi, lo, 1] + [0xFF] * 10 + [0x01]), 'error': 'bad_value'},  # seed over 64 bits
        {'code': raw_code([1, hi, lo, 0x61, 5, sc.text_id('Dwarf') >> 8, sc.text_id('Dwarf') & 0xFF,
                           sc.text_id('Paladin') >> 8, sc.text_id('Paladin') & 0xFF]), 'error': 'bad_value'},
    ]


def build():
    names = rules_engine.load_names()
    fp = sc.rules_fingerprint(names)
    valid = []
    for req in valid_requests(names):
        code = sc.encode_share_code(req['seed'], req['level'], req.get('race'), req.get('class'),
                                    req.get('locks'), names, fp)
        char = rules_engine.generate_character(req['seed'], req['level'], req.get('race'), req.get('class'),
                                               names, req.get('locks'))
        valid.append({'request': req, 'code': code, 'character': {k: char[k] for k in SUMMARY_KEYS}})
    # The same request from other rules: decodes, but says the rules differ
    other = sc.encode_share_code(4242, 10, 'Elf', 'Fighter/Mage', None, names, fp ^ 0x5A5A)
    return {
        'about': 'Share codes that rules_engine/share_codes.py and the Swift package must agree on. '
                 'Built by tests/make_share_codes.py.',
        'format_version': sc.FORMAT_VERSION,
        'rules_fingerprint': fp,
        'valid': valid,
        'other_rules': {'code': other, 'request': {'seed': 4242, 'level': 10, 'race': 'Elf', 'class': 'Fighter/Mage'}},
        'invalid': invalid_codes(fp, valid[4]['code']),
        'pasted': [
            {'text': 'Meet my dwarf: ' + valid[6]['code'] + ' (rolled in Party Roller)', 'code': valid[6]['code']},
            {'text': valid[4]['code'].lower(), 'code': valid[4]['code']},
            {'text': ' ' + valid[4]['code'][3:].replace('-', ' ') + '\n', 'code': valid[4]['code']},
            {'text': valid[5]['code'].replace('-', ' '), 'code': valid[5]['code']},
            {'text': valid[0]['code'][3:].replace('0', 'O').replace('1', 'l'), 'code': valid[0]['code']},
        ],
    }


if __name__ == '__main__':
    data = build()
    with open(OUT, 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1, ensure_ascii=False)
        f.write('\n')
    print('Wrote', len(data['valid']), 'valid and', len(data['invalid']), 'invalid codes to', OUT)
