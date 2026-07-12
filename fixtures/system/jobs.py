import json

import db


def enqueue(kind, payload):
    db.execute(
        "INSERT INTO jobs (kind, payload, status) VALUES (?, ?, 'pending')",
        (kind, json.dumps(payload)),
    )


def next_pending():
    cur = db.execute(
        "SELECT id, kind, payload FROM jobs WHERE status = 'pending' LIMIT 1"
    )
    row = cur.fetchone()
    if row is None:
        return None
    db.execute("UPDATE jobs SET status = 'running' WHERE id = ?", (row[0],))
    return {"id": row[0], "kind": row[1], "payload": json.loads(row[2])}
