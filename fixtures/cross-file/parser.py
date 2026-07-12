def parse_row(line):
    """Parse 'id,name,qty'. Returns None for malformed lines so callers can
    skip bad data."""
    parts = line.split(",")
    if len(parts) != 3:
        return None
    ident, name, qty = parts
    if not qty.strip().isdigit():
        return None
    return {"id": ident.strip(), "name": name.strip(), "qty": int(qty)}
