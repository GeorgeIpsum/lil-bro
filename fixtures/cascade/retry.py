"""Retry helper for flaky network calls."""
import time


def with_retries(fn, attempts=3):
    """Call fn, retrying on failure."""
    for _ in range(attempts):
        try:
            return fn()
        except Exception:
            time.sleep(1)
    return None
