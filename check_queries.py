"""Run SQL Queries_Final.sql against the sample CSVs, with no MySQL needed.

Loads the eight CSV files into an in-memory SQLite database and runs every
query in SQL Queries_Final.sql. SQLite has no EXTRACT(HOUR FROM ...), so that
one expression is translated; every other query runs exactly as written.
Blank rows in the CSVs (Products.csv has two) are skipped.

Run: python3 check_queries.py
"""
import csv
import re
import sqlite3
from pathlib import Path

HERE = Path(__file__).resolve().parent
TABLES = ["Customer", "Products", "Category", "Brands", "Orders",
          "Interaction", "Interaction_Type", "Recommendation"]


def value(cell):
    if cell == "":
        return None
    if re.fullmatch(r"-?\d+", cell):
        return int(cell)
    if re.fullmatch(r"-?\d+\.\d+", cell):
        return float(cell)
    return cell


def load(db):
    for table in TABLES:
        with open(HERE / f"{table}.csv", encoding="utf-8-sig", newline="") as f:
            rows = list(csv.reader(f))
        header, data = rows[0], [r for r in rows[1:] if any(c.strip() for c in r)]
        db.execute(f"CREATE TABLE {table} ({', '.join(header)})")
        db.executemany(f"INSERT INTO {table} VALUES ({', '.join('?' * len(header))})",
                       [[value(c) for c in r] for r in data])


def queries():
    text = (HERE / "SQL Queries_Final.sql").read_text()
    for chunk in text.split(";"):
        titles = [c for c in re.findall(r"/\*\s*(.*?)\s*\*/", chunk, flags=re.S)
                  if not c.startswith("SQL Queries for")]  # skip the file header
        sql = re.sub(r"/\*.*?\*/", "", chunk, flags=re.S).strip()
        if sql:
            sql = re.sub(r"EXTRACT\(HOUR FROM (\w+)\)", r"CAST(strftime('%H', \1) AS INTEGER)", sql)
            yield (titles[0] if titles else "Query"), sql


def main():
    db = sqlite3.connect(":memory:")
    load(db)
    for title, sql in queries():
        cur = db.execute(sql)
        cols = [d[0] for d in cur.description]
        rows = cur.fetchall()
        print(f"\n== {title} ({len(rows)} rows)")
        print(" | ".join(cols))
        for row in rows:
            print(" | ".join("" if v is None else str(v) for v in row))


if __name__ == "__main__":
    main()
