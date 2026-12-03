"""Step 3: build the clean tables (chats, turns, users), then run the checks. Stops if a check fails."""
import sys
import duckdb

con = duckdb.connect("data/churntrace.duckdb")
con.execute(open("sql/03_clean.sql", encoding="utf-8").read())

print("--- Cleaning log ---")
for no, rule, before, removed, after in con.execute("SELECT * FROM clean.cleaning_log ORDER BY rule_no").fetchall():
    print(f"rule {no}: {rule}\n   rows before {before:,} | removed {removed:,} | rows after {after:,}")

print("--- Table sizes ---")
for t in ["chats", "turns", "users", "users_ip_only", "users_ip_ua_lang"]:
    print(f"{t}: {con.execute(f'SELECT count(*) FROM clean.{t}').fetchone()[0]:,} rows")

print("--- Heavy keys (top 1% by chat count) ---")
for t in ["users_ip_only", "users", "users_ip_ua_lang"]:
    keys, heavy, cut, chats_share = con.execute(f"""SELECT count(*), count(*) FILTER (WHERE is_heavy),
        min(n_chats) FILTER (WHERE is_heavy), round(100.0*sum(n_chats) FILTER (WHERE is_heavy)/sum(n_chats),1) FROM clean.{t}""").fetchone()
    print(f"{t}: {heavy:,} heavy keys of {keys:,} ({100*heavy/keys:.2f}%), heavy = {cut}+ chats, they own {chats_share}% of all chats")

print("--- Checks ---")
failed = False
for name, bad in con.execute(open("sql/04_checks_clean.sql", encoding="utf-8").read()).fetchall():
    print(("PASS" if bad == 0 else "FAIL"), "-", name, f"({bad:,} bad rows)")
    failed = failed or bad > 0
if failed:
    sys.exit("A check failed. Stopping.")
