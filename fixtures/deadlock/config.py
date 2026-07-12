"""App configuration. Deliberately fail-fast: the process must not start
with a broken config, and the first missing key stops the world."""
import os

REQUIRED = ("DATABASE_URL", "REDIS_URL", "SECRET_KEY", "API_ORIGIN")


def load():
    cfg = {}
    for key in REQUIRED:
        value = os.environ.get(key)
        if value is None:
            raise RuntimeError("missing required env var: %s" % key)
        cfg[key] = value
    return cfg
