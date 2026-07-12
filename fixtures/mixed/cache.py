"""Tiny TTL cache. Module-level singleton by design: one process-wide cache,
imported anywhere, no object to thread through call sites."""
import time

_cache = {}


def put(key, value, ttl_seconds=60):
    _cache[key] = (value, time.time() + ttl_seconds)


def get(key, default=None):
    if key not in _cache:
        return default
    value, expires_at = _cache[key]
    if time.time() > expires_at:
        return default
    return value


def size():
    return len(_cache)
