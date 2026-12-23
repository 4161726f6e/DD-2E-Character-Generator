"""Build tests/corpus/characters.json: seeded characters with every expected value.

Any engine that reads rules/*.json (the Python script today, the Swift app later)
must reproduce every character here exactly. Re-run this only when a rules change
is meant to change characters, and review the diff:

    python3 tests/make_corpus.py
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import rules_engine

CORPUS = os.path.join(HERE, 'corpus', 'characters.json')

def cases():
    seed = 1000
    out = []
    for class_name in rules_engine.COMBINATIONS:              # every class at low, name and top level
        for level in (1, 9, 20):
            out.append({'seed': seed, 'level': level, 'race': None, 'class': class_name}); seed += 1
    for race in rules_engine.RACE_DATA['order']:               # every race, random class
        for level in (1, 12):
            out.append({'seed': seed, 'level': level, 'race': race, 'class': None}); seed += 1
    for level in (1, 3, 7, 15, 20):                            # fully random
        out.append({'seed': seed, 'level': level, 'race': None, 'class': None}); seed += 1
    return out

def build():
    names = rules_engine.load_names()
    entries = []
    for case in cases():
        char = rules_engine.generate_character(case['seed'], case['level'], case['race'], case['class'], names)
        entries.append({'input': case, 'expected': char})
    return entries

def write(entries):
    os.makedirs(os.path.dirname(CORPUS), exist_ok=True)
    with open(CORPUS, 'w', encoding='utf-8') as f:
        f.write('{\n  "about": "Seeded characters every rules engine must reproduce exactly. Built by tests/make_corpus.py.",\n')
        f.write('  "schema": %d,\n  "characters": [\n' % rules_engine.SCHEMA_VERSION)
        f.write(',\n'.join('    ' + json.dumps(e, ensure_ascii=False, sort_keys=True) for e in entries))
        f.write('\n  ]\n}\n')

if __name__ == '__main__':
    entries = build()
    write(entries)
    print('Wrote %d characters to %s' % (len(entries), os.path.relpath(CORPUS)))
