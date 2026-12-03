"""Step 2: load raw data into DuckDB, then run the checks. Stops if a check fails."""
import sys
import duckdb

con = duckdb.connect("data/churntrace.duckdb")
con.execute(open("sql/01_load_raw.sql", encoding="utf-8").read())
n = con.execute("SELECT count(*) FROM raw.wildchat").fetchone()[0]
print(f"loaded {n:,} rows into raw.wildchat")

rows = con.execute(open("sql/02_checks_raw.sql", encoding="utf-8").read()).fetchall()
failed = False
for name, bad in rows:
    print(("PASS" if bad == 0 else "FAIL"), "-", name, f"({bad} bad rows)")
    failed = failed or bad > 0

# Info only (not a failure): repeated chat ids are expected in raw. Step 3 removes them.
dup = con.execute("""SELECT count(*) - count(DISTINCT conversation_hash) FROM raw.wildchat""").fetchone()[0]
print(f"INFO - repeated chat ids in raw: {dup:,} (removed in step 3)")
if failed:
    sys.exit("A check failed. Stopping.")
