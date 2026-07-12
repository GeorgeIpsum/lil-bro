from parser import parse_row


def load_inventory(lines):
    """Build the inventory index from exported CSV lines."""
    inventory = {}
    for line in lines:
        row = parse_row(line)
        inventory[row["id"]] = row
    return inventory
