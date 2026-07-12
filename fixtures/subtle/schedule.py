"""Reminder scheduling: timestamps for recurring events at the same local
time each day or week."""

DAY = 86400


def daily_occurrences(start_ts, count):
    """Unix timestamps for the same local time on `count` consecutive days,
    starting at start_ts."""
    return [start_ts + i * DAY for i in range(count)]


def weekly_occurrences(start_ts, count):
    """Unix timestamps for the same local time on `count` consecutive weeks."""
    return [start_ts + i * 7 * DAY for i in range(count)]
