# Тесты lab5

Каждый тест собирает копию `../lab.asm` (с `base db 10` или `16`), запускает её через `asm`
с двумя строками ввода и сверяет сумму и произведение с Python.

```sh
uv run pytest                          # все тесты, параллельно на всех ядрах
uv run pytest test_edge.py             # только граничные случаи
RANDOM_N=2000 uv run pytest test_random.py
uv run pytest -k hex -n 4
```

Один прогон `asm` около 1.7 с, поэтому тесты идут через `pytest-xdist`, у каждого воркера своя папка.
