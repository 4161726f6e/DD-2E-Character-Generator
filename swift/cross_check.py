"""Roll the same characters with the Swift and Python engines and compare them.

The corpus pins 97 characters; this checks thousands more: every class at every
level, every race at every level, and fully random characters.

    swift build -c release --product dd2e-rules
    python3 swift/cross_check.py "$(swift build -c release --show-bin-path)/dd2e-rules" [--per-case 10]
"""
import argparse, json, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT)
import rules_engine as e

LOCK_CASES = [
    {'abilities': {'STR': 18}},
    {'abilities': {'INT': 17, 'CHA': 5}, 'gender': 'Female'},
    {'abilities': {'DEX': 3, 'WIS': 16}, 'name': 'Ada'},
    {'gender': 'Male', 'name': 'Bram'},
]

def batches(per_case):
    seed = 500000
    for c in e.COMBINATIONS:
        for level in range(1, 21):
            yield seed, per_case, level, None, c; seed += per_case
    for r in e.RACE_DATA['order']:
        for level in range(1, 21):
            yield seed, per_case, level, r, None; seed += per_case
    for level in range(1, 21):
        yield seed, per_case * 20, level, None, None; seed += per_case * 20

def locked_batches(per_case):
    seed = 900000
    for locks in LOCK_CASES:
        for level in (1, 5, 10, 20):
            yield seed, per_case * 5, level, None, None, locks; seed += per_case * 5

def main():
    p = argparse.ArgumentParser()
    p.add_argument('binary')
    p.add_argument('--per-case', type=int, default=10)
    args = p.parse_args()
    names = e.load_names()
    compared = mismatches = 0
    cases = [b + (None,) for b in batches(args.per_case)] + list(locked_batches(args.per_case))
    for seed, count, level, race, cls, locks in cases:
        cmd = [args.binary, '--rules', os.path.join(ROOT, 'rules'), '--seed', str(seed),
               '--count', str(count), '--level', str(level)]
        if race: cmd += ['--race', race]
        if cls: cmd += ['--class', cls]
        for a, v in ((locks or {}).get('abilities') or {}).items():
            cmd += ['--lock-' + a, str(v)]
        if locks and 'gender' in locks: cmd += ['--lock-gender', locks['gender']]
        if locks and 'name' in locks: cmd += ['--lock-name', locks['name']]
        lines = subprocess.run(cmd, check=True, capture_output=True, text=True).stdout.splitlines()
        assert len(lines) == count, (cmd, len(lines))
        for i, line in enumerate(lines):
            want = json.loads(json.dumps(e.generate_character(seed + i, level, race, cls, names, locks)))
            got = json.loads(line)
            compared += 1
            if got != want:
                mismatches += 1
                if mismatches <= 5:
                    print('Mismatch: seed %d level %d race %s class %s, fields %s' % (
                        seed + i, level, race, cls, sorted(k for k in want if want[k] != got.get(k))))
    print('Compared %d characters: %d mismatches' % (compared, mismatches))
    return 1 if mismatches else 0

if __name__ == '__main__':
    sys.exit(main())
