"""Shared conventions. Index zero is the identity, a*b means first a then b."""
import csv
import hashlib
import itertools
import json
import math
import random
from fractions import Fraction as F
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DIGEST = '2c8e04b25850266d2d766a775878e33ec3dda852b70900033f067b2d385e44f1'


def require(condition, message):
    if not condition:
        raise ValueError(message)


def protocol():
    raw = (ROOT / 'PREREGISTRATION.json').read_bytes()
    require(hashlib.sha256(raw).hexdigest() == DIGEST and
            (ROOT / 'PREREGISTRATION.sha256').read_text() == DIGEST+'  PREREGISTRATION.json\n',
            'unregistered protocol')
    return json.loads(raw)


def rng(*key):
    return random.Random('|'.join(map(str, key)))


def sigmoid(x):
    return 1 / (1 + math.exp(-x))


def write(out, name, rows):
    with (out / (name+'.csv')).open('w', newline='', encoding='utf8') as handle:
        table = csv.DictWriter(handle, fieldnames=list(rows[0]), lineterminator='\n')
        table.writeheader()
        table.writerows(rows)


def encode(x):
    return json.dumps(x, separators=(',', ':'))


class Group:
    def __init__(self, name):
        self.name = name
        self.q = {'Z2': 2, 'Z3': 3, 'S3': 6}[name]
        self.states = range(self.q)
        if name == 'S3':
            p = list(itertools.permutations(range(3)))
            self.mul = [[p.index(tuple(b[i] for i in a)) for b in p] for a in p]
        else:
            self.mul = [[(a+b) % self.q for b in self.states] for a in self.states]
        self.inv = [row.index(0) for row in self.mul]
        self.rel = [self.mul[i] for i in self.inv]

    def wrong(self, a, stream):
        return self.mul[a][stream.randrange(1, self.q)]
