def mean_latency(samples):
    return sum(s["latency_ms"] for s in samples) / len(samples)
