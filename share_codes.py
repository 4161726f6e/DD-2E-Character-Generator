#######################################
# AD&D 2nd Edition                    #
# Random Character Generator:         #
#  Share codes                        #
#                                     #
# A share code is the request that    #
#  built a character (seed, level,    #
#  the race and class asked for, and  #
#  any field locks), packed into a    #
#  short code like 2E-0B8M-...        #
#  Anyone with the same rules rolls   #
#  the identical character from it.   #
#  The Swift package reads and writes #
#  the same codes (ShareCode.swift);  #
#  tests/corpus/share_codes.json      #
#  holds codes both must agree on.    #
#######################################

import os, re

import rules_engine
from rules_engine import ABILITIES, COMBINATIONS, RACES, RulesError

FORMAT_VERSION = 1
PREFIX = '2E-'
ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ'   # Crockford base32: no I, L, O or U

# The rules files a fingerprint covers, in this order (the same list as
#  RulesData.fileNames in Swift)
RULES_FILES = ['abilities.json', 'races.json', 'classes.json', 'class_groups.json',
               'class_features.json', 'spells.json', 'equipment.json', 'nonweapon_proficiencies.json']


class ShareCodeError(RulesError):
    """kind is one of: not_a_code, typo, cut_short, newer_version, bad_value,
    unknown_name. The Swift package uses the same kinds."""
    def __init__(self, kind, message):
        super().__init__(message)
        self.kind = kind

def _not_a_code():
    return ShareCodeError('not_a_code', 'That doesn\'t look like a share code.')

def _typo():
    return ShareCodeError('typo', 'This share code has a typo: a character is wrong, missing or extra.')

def _cut_short():
    return ShareCodeError('cut_short', 'This share code is cut short.')

def _bad(message):
    return ShareCodeError('bad_value', message)


#--------------------------------------
# FNV-1a, folded to 16 bits: short
#  ids for names and a rules check
#--------------------------------------
def fnv1a32(data, h=0x811C9DC5):
    for b in data:
        h ^= b
        h = (h * 0x01000193) & 0xFFFFFFFF
    return h

def fold16(h):
    return (h >> 16) ^ (h & 0xFFFF)

def text_id(text):
    return fold16(fnv1a32(text.encode('utf-8')))

#--------------------------------------
# Which rules a code was made with: a
#  16-bit check over the rules files
#  (line endings ignored) and the two
#  name lists. A code from other rules
#  still decodes, with a warning, since
#  the same seed may roll differently.
#--------------------------------------
def rules_fingerprint(names=None, rules_dir=None):
    rules_dir = rules_dir or rules_engine.RULES_DIR
    names = names or rules_engine.load_names()
    h = 0x811C9DC5
    for filename in RULES_FILES:
        with open(os.path.join(rules_dir, filename), 'rb') as f:
            content = f.read().replace(b'\r', b'')
        h = fnv1a32(filename.encode('utf-8') + b'\0' + content + b'\0', h)
    for gender in ('Male', 'Female'):
        h = fnv1a32('\n'.join(names[gender]).encode('utf-8') + b'\0', h)
    return fold16(h)

#--------------------------------------
# Base32 and varints
#--------------------------------------
def to_base32(data):
    bits = ''.join(format(b, '08b') for b in data)
    bits += '0' * (-len(bits) % 5)
    return ''.join(ALPHABET[int(bits[i:i + 5], 2)] for i in range(0, len(bits), 5))

def from_base32(text):
    bits = ''
    for ch in text:
        i = ALPHABET.find(ch)
        if i < 0:
            raise _not_a_code()
        bits += format(i, '05b')
    whole = len(bits) // 8 * 8
    if '1' in bits[whole:] or len(bits) - whole >= 5:
        raise _typo()
    return bytes(int(bits[i:i + 8], 2) for i in range(0, whole, 8))

def put_varint(out, n):
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return

class _Reader:
    def __init__(self, data):
        self.data, self.i = data, 0

    def byte(self):
        if self.i >= len(self.data):
            raise _cut_short()
        b = self.data[self.i]
        self.i += 1
        return b

    def u16(self):
        return self.byte() << 8 | self.byte()

    def varint(self):
        n, shift = 0, 0
        while True:
            b = self.byte()
            n |= (b & 0x7F) << shift
            if not b & 0x80:
                return n
            shift += 7
            if shift > 63:
                raise _bad('This share code has a seed that is too large.')

    def take(self, count):
        if self.i + count > len(self.data):
            raise _cut_short()
        part = self.data[self.i:self.i + count]
        self.i += count
        return part

#--------------------------------------
# Lookups by 16-bit id
#--------------------------------------
def _find(items, ident, what):
    found = [x for x in items if text_id(x) == ident]
    if not found:
        raise ShareCodeError('unknown_name', 'This share code names a ' + what + ' these rules don\'t have.')
    return found[0]

#--------------------------------------
# Request -> code
#--------------------------------------
def encode_share_code(seed, level=1, race=None, class_name=None, locks=None, names=None, fingerprint=None):
    if not isinstance(seed, int) or not 0 <= seed < 2 ** 64:
        raise _bad('A share code needs a seed from 0 to 2^64 - 1.')
    if not 1 <= level <= 20:
        raise _bad('Character level can only be 1-20')
    if race is not None and race not in RACES:
        raise _bad('Race ' + race + ' is not a valid option.')
    if class_name is not None and class_name not in COMBINATIONS:
        raise _bad('Class ' + class_name + ' is not a valid option.')
    locks = rules_engine.check_locks(locks)
    names = names or rules_engine.load_names()
    if fingerprint is None:
        fingerprint = rules_fingerprint(names)

    out = bytearray([FORMAT_VERSION, fingerprint >> 8, fingerprint & 0xFF])
    out.append(level | (0x20 if race else 0) | (0x40 if class_name else 0) | (0x80 if locks else 0))
    put_varint(out, seed)
    for text in (race, class_name):
        if text:
            ident = text_id(text)
            out += bytes([ident >> 8, ident & 0xFF])
    if locks:
        abilities = locks.get('abilities', {})
        mask = 0
        for bit, a in enumerate(ABILITIES):
            if a in abilities:
                mask |= 1 << bit
        if 'gender' in locks:
            mask |= 0x40
        if 'name' in locks:
            mask |= 0x80
        out.append(mask)
        nibbles = [abilities[a] - 3 for a in ABILITIES if a in abilities]
        if len(nibbles) % 2:
            nibbles.append(0)
        for i in range(0, len(nibbles), 2):
            out.append(nibbles[i] << 4 | nibbles[i + 1])
        if 'gender' in locks:
            out.append(0 if locks['gender'] == 'Male' else 1)
        if 'name' in locks:
            name = locks['name']
            for kind, gender in ((0, 'Male'), (1, 'Female')):
                if name in names[gender]:
                    ident = text_id(name)
                    out += bytes([kind, ident >> 8, ident & 0xFF])
                    break
            else:
                raw = name.encode('utf-8')
                out.append(2)
                put_varint(out, len(raw))
                out += raw
    out.append(fnv1a32(bytes(out)) & 0xFF)
    body = to_base32(bytes(out))
    return PREFIX + '-'.join(body[i:i + 4] for i in range(0, len(body), 4))

#--------------------------------------
# Find a code in pasted text: the
#  first "2E-" followed by groups
#  joined by dashes. With no "2E-",
#  the whole text is the code, and
#  spaces and dashes in it are
#  ignored. Letters a reader might mix
#  up (O, I, L) count as 0, 1 and 1.
#--------------------------------------
def clean_code(text):
    upper = text.upper()
    m = re.search(r'2E-([0-9A-Z]+(?:-[0-9A-Z]+)*)', upper)
    if m:
        body = m.group(1).replace('-', '')
    else:
        body = re.sub(r'[\s-]', '', upper)
        if body.startswith('2E'):   # a code body always starts with 0, so this is the prefix
            body = body[2:]
    return body.translate(str.maketrans('OIL', '011'))

#--------------------------------------
# Code -> request. Returns seed, level,
#  race, class_name, locks (as
#  check_locks shapes them) and
#  rules_match (False when the code was
#  made with other rules)
#--------------------------------------
def decode_share_code(text, names=None, fingerprint=None):
    body = clean_code(text)
    if not body.startswith('0'):     # every code starts with 0 (its version byte is small)
        raise _not_a_code()
    data = from_base32(body)
    if len(data) < 6:
        raise _cut_short()
    if fnv1a32(data[:-1]) & 0xFF != data[-1]:
        raise _typo()
    r = _Reader(data[:-1])
    version = r.byte()
    if version != FORMAT_VERSION:
        raise ShareCodeError('newer_version', 'This share code comes from a newer version of the app.')
    made_with = r.u16()
    names = names or rules_engine.load_names()
    if fingerprint is None:
        fingerprint = rules_fingerprint(names)
    head = r.byte()
    level = head & 0x1F
    if not 1 <= level <= 20:
        raise _bad('This share code has a level outside 1-20.')
    seed = r.varint()
    if seed >= 2 ** 64:
        raise _bad('This share code has a seed that is too large.')
    race = _find(rules_engine.RACE_DATA['order'], r.u16(), 'race') if head & 0x20 else None
    class_name = _find(list(COMBINATIONS), r.u16(), 'class') if head & 0x40 else None
    locks = {}
    if head & 0x80:
        mask = r.byte()
        locked = [a for bit, a in enumerate(ABILITIES) if mask >> bit & 1]
        nibbles = []
        for _ in range((len(locked) + 1) // 2):
            b = r.byte()
            nibbles += [b >> 4, b & 0x0F]
        if locked:
            locks['abilities'] = {a: nibbles[i] + 3 for i, a in enumerate(locked)}
        if mask & 0x40:
            g = r.byte()
            if g > 1:
                raise _bad('This share code has an unknown gender.')
            locks['gender'] = 'Male' if g == 0 else 'Female'
        if mask & 0x80:
            kind = r.byte()
            if kind in (0, 1):
                locks['name'] = _find(names['Male' if kind == 0 else 'Female'], r.u16(), 'name')
            elif kind == 2:
                try:
                    locks['name'] = r.take(r.varint()).decode('utf-8')
                except UnicodeDecodeError:
                    raise _bad('This share code has a damaged name.')
            else:
                raise _bad('This share code has a damaged name.')
        if not locks:
            raise _bad('This share code has an empty lock list.')
        try:
            locks = rules_engine.check_locks(locks)
        except RulesError as error:
            raise _bad(str(error))
    if r.i != len(r.data):
        raise _bad('This share code has extra characters at the end.')
    if race and class_name and class_name not in RACES[race]['classes']:
        raise _bad(race + ' ' + class_name + ' is not a valid option.')
    return {'seed': seed, 'level': level, 'race': race, 'class_name': class_name,
            'locks': locks, 'rules_match': made_with == fingerprint}

#--------------------------------------
# Rebuild the character a code names
#--------------------------------------
def character_from_code(text, names=None):
    names = names or rules_engine.load_names()
    req = decode_share_code(text, names)
    char = rules_engine.generate_character(req['seed'], req['level'], req['race'], req['class_name'],
                                           names, req['locks'] or None)
    return char, req['rules_match']
