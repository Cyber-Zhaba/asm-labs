"""Случайные пары чисел. RANDOM_N - сколько на каждое основание, RANDOM_SEED - зерно."""

import os
import random

import pytest

from lab import MAXLEN, expect

N = int(os.environ.get("RANDOM_N", "400"))
SEED = int(os.environ.get("RANDOM_SEED", "20261207"))
ALPHA = "0123456789ABCDEF"


def number(rng: random.Random, base: int) -> str:
    kind = rng.random()
    n = rng.randint(1, MAXLEN)
    top = ALPHA[base - 1]
    if kind < 0.55:
        s = "".join(rng.choice(ALPHA[:base]) for _ in range(n))
    elif kind < 0.65:
        s = top * n                                   # переносы по всей длине
    elif kind < 0.75:
        s = "1" + "0" * (n - 1)                       # заёмы по всей длине
    elif kind < 0.82:
        s = "0" * rng.randint(1, n) + "".join(rng.choice(ALPHA[:base]) for _ in range(rng.randint(0, MAXLEN - n)))
        s = s[:MAXLEN] or "0"                         # ведущие нули
    elif kind < 0.9:
        s = rng.choice(ALPHA[:base])                  # одна цифра
    else:
        s = "".join(rng.choice(ALPHA[:base]) for _ in range(MAXLEN))
    if base == 16 and rng.random() < 0.3:
        s = s.lower()
    if rng.random() < 0.5:
        s = "-" + s
    return s


def pair(rng: random.Random, base: int) -> tuple[str, str]:
    a = number(rng, base)
    r = rng.random()
    if r < 0.1:                                       # противоположные числа
        b = a[1:] if a.startswith("-") else "-" + a
    elif r < 0.2:                                     # тот же модуль, другая младшая цифра
        digits = a.lstrip("-")
        last = ALPHA[:base].index(digits[-1].upper())
        b = ("-" if rng.random() < 0.5 else "") + digits[:-1] + ALPHA[(last + rng.choice([1, base - 1])) % base]
    else:
        b = number(rng, base)
    return a, b


CASES = []
for base in (10, 16):
    rng = random.Random(SEED * 31 + base)
    CASES += [(base, *pair(rng, base)) for _ in range(N)]


@pytest.mark.parametrize("base,a,b", CASES, ids=[f"b{c[0]}:{c[1]}:{c[2]}" for c in CASES])
def test_random(labs, base, a, b):
    got = labs(base).run(a, b)
    assert got == expect(a, b, base), f"base={base} a={a!r} b={b!r}"
