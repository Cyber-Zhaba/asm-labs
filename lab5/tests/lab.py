"""Запуск lab.asm через утилиту asm и модель ожидаемого ответа."""

import os
import re
import subprocess
from pathlib import Path

SOURCE = Path(os.environ.get("LAB_ASM", Path(__file__).resolve().parent.parent / "lab.asm"))
MAXLEN = int(re.search(r"MAXLEN\s+equ\s+(\d+)", SOURCE.read_text()).group(1))
# 0Ah хранит не больше (размер буфера - 1) символов, остальное отбрасывает
BUFCHARS = MAXLEN + int(re.search(r"buf1\s+db\s+MAXLEN\+(\d+)", SOURCE.read_text()).group(1)) - 1
BAD = "BAD"


class Lab:
    """Копия lab.asm с заданным base в отдельной папке: свой build/, можно гонять параллельно."""

    def __init__(self, workdir: Path, base: int):
        src, n = re.subn(r"(^\s*base\s+db\s+)\d+", rf"\g<1>{base}", SOURCE.read_text(), count=1, flags=re.M)
        assert n == 1, "в lab.asm не нашлось строки `base db N`"
        self.dir = workdir
        self.base = base
        (workdir / "t.asm").write_text(src)

    def run(self, a: str, b: str) -> str | list[str]:
        out = self.dir / "build" / "OUT.TXT"
        out.unlink(missing_ok=True)
        p = subprocess.run(
            ["asm", "t", f"-i={a}", f"-i={b}", "-t", "60"],
            cwd=self.dir, capture_output=True, text=True, timeout=180,
        )
        if not out.exists():
            raise AssertionError(f"нет OUT.TXT (rc={p.returncode})\n{p.stdout}\n{p.stderr}")
        text = out.read_bytes().decode("cp866", errors="replace")
        # эхо 0Ah кончается CR, за ним CR LF от NEWLINE
        parts = text.split("\r\r\n", 2)
        if len(parts) != 3:
            raise AssertionError(f"не разобрал вывод: {text!r}")
        rest = parts[2]
        if "bad number" in rest:
            return BAD
        lines = [l for l in rest.split("\r\n") if l != ""]
        return lines


def fmt(n: int, base: int) -> str:
    digits = format(abs(n), "X" if base == 16 else "d")
    return ("-" if n < 0 else "") + digits


def parse(s: str, base: int) -> int | None:
    s = s[:BUFCHARS]
    neg = s.startswith("-")
    digits = s[1:] if neg else s
    if not 1 <= len(digits) <= MAXLEN:
        return None
    alphabet = "0123456789ABCDEF"[:base]
    if any(c.upper() not in alphabet for c in digits) or not digits.isascii():
        return None
    v = int(digits, base)
    return -v if neg else v


def expect(a: str, b: str, base: int, strict_length: bool = True) -> str | list[str]:
    """Ожидаемый вывод. strict_length: слишком длинный ввод должен давать ошибку,
    а не молча обрезаться буфером 0Ah."""
    if strict_length and any(len(s.lstrip("-")) > MAXLEN or len(s) > BUFCHARS for s in (a, b)):
        return BAD
    x, y = parse(a, base), parse(b, base)
    if x is None or y is None:
        return BAD
    return [fmt(x + y, base), fmt(x * y, base)]
