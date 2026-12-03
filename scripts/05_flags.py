"""Step 4 (round 2): build the failure flags and print COUNTS ONLY. No chat text is printed or saved."""
import csv
import hashlib
import os
import sys

import duckdb
import pandas as pd

pd.set_option("display.width", 200)
con = duckdb.connect("data/churntrace.duckdb")

# Guard: once the rules are frozen, the phrase lists may not change silently.
if os.path.exists("config/frozen/fingerprints.txt"):
    for line in open("config/frozen/fingerprints.txt"):
        name, frozen_hash = line.split()
        if hashlib.sha256(open(f"config/{name}", "rb").read()).hexdigest() != frozen_hash:
            sys.exit(f"Rules are frozen but {name} has changed. Delete config/frozen to change a rule on purpose, and record why.")


def load_list(table, path):
    rows = list(csv.DictReader(open(path, encoding="utf-8-sig")))
    con.execute(f"CREATE OR REPLACE TEMP TABLE {table} (phrase VARCHAR, strength VARCHAR)")
    con.executemany(f"INSERT INTO {table} VALUES (?, ?)", [(r["phrase"], r["strength"]) for r in rows])
    print(f"{table}: {len(rows)} phrases")


load_list("refusal_list", "config/refusal_phrases.csv")
load_list("pushback_list", "config/pushback_phrases.csv")
con.execute(open("sql/05_flags.sql", encoding="utf-8").read())

print("\n--- Who can be judged ---")
print(con.sql("""SELECT (language = 'English') AS english, multi_turn, count(*) AS chats
                 FROM labels.chat_flags GROUP BY ALL ORDER BY ALL""").df().to_string(index=False))

print("\n--- Main flags ---")
print(con.sql("""
SELECT scope, flag, judged, flagged, round(100.0 * flagged / judged, 2) AS pct FROM (
  SELECT 'all chats' AS scope, 'refusal' flag, count(*) judged, count(*) FILTER (WHERE flag_refusal) flagged FROM labels.chat_flags
  UNION ALL SELECT 'all chats', 'pushback (strong)', count(flag_pushback), count(*) FILTER (WHERE flag_pushback) FROM labels.chat_flags
  UNION ALL SELECT 'all chats', 'any failure', count(*), count(*) FILTER (WHERE flag_any) FROM labels.chat_flags
  UNION ALL SELECT 'English', 'refusal', count(*), count(*) FILTER (WHERE flag_refusal) FROM labels.chat_flags WHERE language='English'
  UNION ALL SELECT 'English', 'pushback (strong)', count(flag_pushback), count(*) FILTER (WHERE flag_pushback) FROM labels.chat_flags WHERE language='English'
  UNION ALL SELECT 'English', 'any failure', count(*), count(*) FILTER (WHERE flag_any) FROM labels.chat_flags WHERE language='English'
  UNION ALL SELECT 'English, 2+ turns', 'refusal', count(*), count(*) FILTER (WHERE flag_refusal) FROM labels.chat_flags WHERE language='English' AND multi_turn
  UNION ALL SELECT 'English, 2+ turns', 'any failure', count(*), count(*) FILTER (WHERE flag_any) FROM labels.chat_flags WHERE language='English' AND multi_turn
) ORDER BY scope, flag""").df().to_string(index=False))

print("\n--- English chats with 2+ turns: overlap ---")
print(con.sql("""SELECT flag_refusal AS refusal, flag_pushback AS pushback_strong, count(*) AS chats
                 FROM labels.chat_flags WHERE language='English' AND multi_turn GROUP BY ALL ORDER BY chats DESC""").df().to_string(index=False))

print("\n--- Side checks (counts only, all chats) ---")
print(con.sql("""SELECT
  count(*) FILTER (WHERE f.flag_refusal) AS refusal_main,
  count(*) FILTER (WHERE a.refusal_any_length) AS refusal_no_length_rule,
  count(*) FILTER (WHERE a.refusal_any_reply_300) AS refusal_any_reply,
  count(*) FILTER (WHERE a.refusal_wide_5000) AS refusal_wide_window,
  count(*) FILTER (WHERE f.flag_pushback) AS pushback_strong_main,
  count(*) FILTER (WHERE a.pushback_weak_only) AS pushback_weak_only_side,
  count(*) FILTER (WHERE a.pushback_strong_or_weak) AS pushback_strong_or_weak
  FROM labels.chat_flags f JOIN labels.chat_flags_alt a USING (chat_key)""").df().T.rename(columns={0: "chats"}).to_string())

for kind in ["refusal", "pushback"]:
    print(f"\n--- {kind}: chats matched per phrase (English only) ---")
    print(con.sql(f"""SELECT strength, phrase, english_chats_first_300 AS english_chats
                      FROM labels.phrase_counts WHERE kind='{kind}' ORDER BY strength DESC, english_chats_first_300 DESC""").df().to_string(index=False))
