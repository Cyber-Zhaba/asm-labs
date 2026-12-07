import pytest

from lab import Lab


@pytest.fixture(scope="session")
def labs(tmp_path_factory):
    """По копии программы на каждое основание; у каждого воркера xdist свои."""
    cache = {}

    def get(base: int) -> Lab:
        if base not in cache:
            cache[base] = Lab(tmp_path_factory.mktemp(f"base{base}"), base)
        return cache[base]

    return get
