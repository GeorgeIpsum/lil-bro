def parse_report(text):
    """Parse a latency report (one float per line). Raises ValueError on
    empty or blank input, so downstream consumers always receive at least
    one sample."""
    lines = [line for line in text.splitlines() if line.strip()]
    if not lines:
        raise ValueError("empty report")
    return [{"latency_ms": float(line)} for line in lines]
