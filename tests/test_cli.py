"""The command line still works for every output."""
import json, os, subprocess, sys
import pytest

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(REPO, '2E_character_generator.py')

def run(args, cwd):
    return subprocess.run([sys.executable, SCRIPT] + args, cwd=cwd, capture_output=True, text=True, timeout=120)

def test_json_output_is_reproducible(tmp_path):
    a = run(['-o', 'json', '-s', '7', '-l', '5', '-n', '3'], tmp_path)
    b = run(['-o', 'json', '-s', '7', '-l', '5', '-n', '3'], tmp_path)
    assert a.returncode == 0, a.stderr
    assert a.stdout == b.stdout
    chars = json.loads(a.stdout)
    assert [c['seed'] for c in chars] == [7, 8, 9]

@pytest.mark.parametrize('cls', ['Fighter', 'Priest', 'Bard', 'Ranger', 'Paladin', 'Wizard', 'Fighter/Mage/Thief', 'Cleric/Ranger', 'Fighter/Mage/Druid'])
def test_console_output(tmp_path, cls):
    out = run(['-o', 'con', '-s', '3', '-l', '12', '-c', cls], tmp_path)
    assert out.returncode == 0, out.stderr
    assert 'Seed: 3' in out.stdout
    again = run(['-o', 'con', '-s', '3', '-l', '12', '-c', cls], tmp_path)
    assert out.stdout == again.stdout

@pytest.mark.parametrize('cls', ['Fighter', 'Priest', 'Bard', 'Fighter/Mage/Cleric', 'Illusionist/Thief'])
def test_pdf_output(tmp_path, cls):
    pytest.importorskip('reportlab')
    out = run(['-s', '11', '-l', '10', '-c', cls], tmp_path)
    assert out.returncode == 0, out.stderr
    pdfs = list((tmp_path / '2E_Character_Sheets').glob('*-11.pdf'))
    assert len(pdfs) == 1

def test_bad_request_message(tmp_path):
    out = run(['-o', 'con', '-c', 'Mage', '-r', 'Dwarf'], tmp_path)
    assert 'is not a valid option' in out.stdout
