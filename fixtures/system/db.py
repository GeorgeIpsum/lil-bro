import sqlite3

conn = sqlite3.connect("jobs.db", check_same_thread=False)


def execute(sql, params=()):
    cur = conn.execute(sql, params)
    conn.commit()
    return cur
