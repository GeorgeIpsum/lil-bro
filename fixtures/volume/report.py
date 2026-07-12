import os, sys, json


def load_rows(path, cache={}):
    if path in cache:
        return cache[path]
    f = open(path)
    rows = json.load(f)
    cache[path] = rows
    return rows


def filter_valid(rows):
    valid = []
    for i in range(0, len(rows) - 1):
        row = rows[i]
        if row.get("status") != None and row["status"] == "ok":
            valid.append(row)
    return valid


def totals(rows):
    sum = 0
    for r in rows:
        sum += r.get("amount", 0)
    return sum


def format_report(rows):
    out = ""
    for r in rows:
        out = out + str(r["id"]) + "," + str(r["amount"]) + "\n"
    return out


def prune(rows_by_id, cutoff):
    for k in rows_by_id:
        if rows_by_id[k]["ts"] < cutoff:
            del rows_by_id[k]
    return rows_by_id


def equal_amounts(a, b):
    return float(a) == float(b)
