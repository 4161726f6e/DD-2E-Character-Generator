"""The repo ships game mechanics only: no copied spell descriptions, no
spells named after Wizards of the Coast characters, and an MIT licence."""
import csv, json, os, re
import pytest

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAMES = re.compile(r"Bigby|Drawmij|Evard|Leomund|Melf|Mordenkainen|Nystul|Otiluke|Otto's|Rary|Serten|Tasha|Tenser")

def read(name):
    with open(os.path.join(REPO, name), encoding='utf-8-sig', newline='') as f:
        return list(csv.reader(f))

@pytest.mark.parametrize('name,rows,columns', [('wizard_spells.csv', 312, 9), ('priest_spells.csv', 174, 10)])
def test_spell_files_hold_mechanics_only(name, rows, columns):
    data = read(name)
    assert 'Description' not in data[0]
    assert len(data) - 1 == rows                 # spell picks use fixed row ranges
    assert all(len(r) == columns for r in data)
    assert all(len(cell) < 120 for r in data for cell in r)

@pytest.mark.parametrize('name', ['wizard_spells.csv', 'priest_spells.csv'])
def test_no_wizards_of_the_coast_character_names(name):
    assert not [r[1] for r in read(name) if NAMES.search(r[1])]

def test_rules_data_has_no_character_names():
    for f in os.listdir(os.path.join(REPO, 'rules')):
        if f.endswith('.json'):
            with open(os.path.join(REPO, 'rules', f), encoding='utf-8') as fh:
                assert not NAMES.search(fh.read()), f

def test_mit_licence():
    with open(os.path.join(REPO, 'LICENSE'), encoding='utf-8') as f:
        text = f.read()
    assert text.startswith('MIT License') and 'Aaron Walker' in text
