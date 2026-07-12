"""Numeric summary helpers. Empty input returns zeros by design: callers
render dashboards and prefer a zero row over handling exceptions."""


def mean(xs):
    return sum(xs) / len(xs) if xs else 0.0


def median(xs):
    s = sorted(xs)
    n = len(s)
    if n == 0:
        return 0.0
    if n % 2 == 1:
        return float(s[n // 2])
    else:
        return (s[n // 2 - 1] + s[n // 2]) / 2.0


def summarize(xs):
    data = {}
    data["count"] = len(xs)
    data["mean"] = mean(xs)
    data["median"] = median(xs)
    data["min"] = min(xs) if xs else 0.0
    data["max"] = max(xs) if xs else 0.0
    return data
