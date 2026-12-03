"""Step 4: build the failure flags and print COUNTS ONLY. No chat text is printed or saved."""
import csv
import duckdb
import pandas as pd

pd.set_option("display.width", 200)
con = duckdb.connect("data/churntrace.duckdb")

# Guard: once the rules are frozen, the phrase lists may not change silently.
import hashlib, os, sys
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

print("\n--- Draft flags (rule as drafted) ---")
print(con.sql("""
SELECT scope, flag, judged, flagged, round(100.0 * flagged / judged, 2) AS pct FROM (
  SELECT 'all chats' AS scope, 'refusal' flag, count(*) judged, count(*) FILTER (WHERE flag_refusal) flagged FROM labels.chat_flags
  UNION ALL SELECT 'all chats', 'repeat', count(flag_repeat), count(*) FILTER (WHERE flag_repeat) FROM labels.chat_flags
  UNION ALL SELECT 'all chats', 'pushback', count(flag_pushback), count(*) FILTER (WHERE flag_pushback) FROM labels.chat_flags
  UNION ALL SELECT 'all chats', 'any failure', count(*), count(*) FILTER (WHERE flag_any) FROM labels.chat_flags
  UNION ALL SELECT 'English', 'refusal', count(*), count(*) FILTER (WHERE flag_refusal) FROM labels.chat_flags WHERE language='English'
  UNION ALL SELECT 'English', 'repeat', count(flag_repeat), count(*) FILTER (WHERE flag_repeat) FROM labels.chat_flags WHERE language='English'
  UNION ALL SELECT 'English', 'pushback', count(flag_pushback), count(*) FILTER (WHERE flag_pushback) FROM labels.chat_flags WHERE language='English'
  UNION ALL SELECT 'English', 'any failure', count(*), count(*) FILTER (WHERE flag_any) FROM labels.chat_flags WHERE language='English'
  UNION ALL SELECT 'English, 2+ turns', 'refusal', count(*), count(*) FILTER (WHERE flag_refusal) FROM labels.chat_flags WHERE language='English' AND multi_turn
  UNION ALL SELECT 'English, 2+ turns', 'any failure', count(*), count(*) FILTER (WHERE flag_any) FROM labels.chat_flags WHERE language='English' AND multi_turn
) ORDER BY scope, flag""").df().to_string(index=False))

print("\n--- English chats with 2+ turns: how the flags overlap ---")
print(con.sql("""SELECT flag_refusal AS refusal, flag_repeat AS repeat, flag_pushback AS pushback, count(*) AS chats
                 FROM labels.chat_flags WHERE language='English' AND multi_turn GROUP BY ALL ORDER BY chats DESC""").df().to_string(index=False))

print("\n--- Alternatives (counts only, NOT for analysis; all chats) ---")
print(con.sql("""SELECT
  count(*) FILTER (WHERE f.flag_refusal) AS refusal_first_reply_300,
  count(*) FILTER (WHERE a.refusal_any_reply_300) AS refusal_any_reply_300,
  count(*) FILTER (WHERE a.refusal_wide_5000) AS refusal_wide_window,
  count(*) FILTER (WHERE a.refusal_strong_only) AS refusal_strong_phrases_only,
  count(*) FILTER (WHERE f.flag_pushback) AS pushback_draft,
  count(*) FILTER (WHERE a.pushback_wide_5000) AS pushback_wide_window,
  count(*) FILTER (WHERE a.pushback_strong_only) AS pushback_strong_phrases_only,
  count(*) FILTER (WHERE f.flag_repeat) AS repeat_draft_exact,
  count(*) FILTER (WHERE a.repeat_loose_incl_exact) AS repeat_loose
  FROM labels.chat_flags f JOIN labels.chat_flags_alt a USING (chat_key)""").df().T.rename(columns={0: "chats"}).to_string())

for kind in ["refusal", "pushback"]:
    print(f"\n--- {kind}: chats matched per phrase ---")
    print(con.sql(f"""SELECT strength, phrase, chats_first_300 AS first_300_chars, english_chats_first_300 AS english_only, chats_first_5000 AS first_5000_chars
                      FROM labels.phrase_counts WHERE kind='{kind}' ORDER BY strength DESC, chats_first_300 DESC""").df().to_string(index=False))
    missing = con.sql(f"""SELECT phrase FROM {kind}_list WHERE phrase NOT IN (SELECT phrase FROM labels.phrase_counts WHERE kind='{kind}')""").df()
    print(f"phrases that matched nothing: {len(missing)}", list(missing.phrase))
