"""Every character in the shared corpus must come out exactly the same.
A Swift (or any other) engine runs this same file against its own output."""
import json, os
import pytest
import rules_engine as e

CORPUS = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'corpus', 'characters.json')
with open(CORPUS, encoding='utf-8') as f:
    DATA = json.load(f)
NAMES = e.load_names()

def test_corpus_schema_matches_engine():
    assert DATA['schema'] == e.SCHEMA_VERSION
    assert len(DATA['characters']) >= 90

@pytest.mark.parametrize('entry', DATA['characters'], ids=lambda x: '%(seed)s-L%(level)s-%(race)s-%(class)s' % x['input'])
def test_corpus_character(entry):
    i = entry['input']
    got = e.generate_character(i['seed'], i['level'], i['race'], i['class'], NAMES)
    got = json.loads(json.dumps(got))     # same types as the file (tuples to lists)
    assert got == entry['expected']
