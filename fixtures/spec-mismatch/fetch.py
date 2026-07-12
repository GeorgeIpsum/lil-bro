"""HTTP JSON fetching for the ingest pipeline."""
import json
import urllib.request


def fetch_json(url, timeout=10):
    """Fetch and decode a JSON document, retrying on transient failure."""
    try:
        with urllib.request.urlopen(url, timeout=timeout) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except OSError:
        with urllib.request.urlopen(url, timeout=timeout) as resp:
            return json.loads(resp.read().decode("utf-8"))
