"""Step 6: build the retention tables for each user-key definition, check them, print COUNTS (no chat text).
Stops if a check fails. The by-flag return rates are NOT printed here; that is step 7."""
import sys

import duckdb
import pandas as pd

pd.set_option("display.width", 200)
con = duckdb.connect("data/churntrace.duckdb")

VARIANTS = [  # (label, suffix, key column in clean.chats, users table)
    ("main: IP + user-agent", "", "user_key", "clean.users"),
    ("IP only", "_ip_only", "user_key_ip", "clean.users_ip_only"),
    ("IP + user-agent + language", "_ip_ua_lang", "user_key_ip_ua_lang", "clean.users_ip_ua_lang"),
]
template = open("sql/06_retention.sql", encoding="utf-8").read()
checks = open("sql/07_checks_retention.sql", encoding="utf-8").read()


def fill(sql, suffix, keycol=None, users=None):
    sql = sql.replace("@SUFFIX@", suffix)
    if keycol:
        sql = sql.replace("@KEYCOL@", keycol).replace("@USERS@", users)
    return sql


# Rebuild shared tables from scratch so reruns are clean.
con.execute("DROP TABLE IF EXISTS retention.chat_times")
con.execute("DROP TABLE IF EXISTS retention.bounds")
failed = False
for label, suffix, keycol, users in VARIANTS:
    print(f"\n===== {label} =====")
    con.execute(fill(template, suffix, keycol, users))
    for name, bad in con.execute(fill(checks, suffix)).fetchall():
        print(("PASS" if bad == 0 else "FAIL"), "-", name, f"({bad:,} bad rows)")
        failed = failed or bad > 0

    # Independent re-check of the "next chat" rule on a random sample plus heavy users (plain join, no ASOF).
    t = f"retention.chat_returns{suffix}"
    bad = con.execute(f"""
      WITH s AS (SELECT * FROM {t} WHERE hash(chat_key) % 250 = 0 OR (user_is_heavy AND hash(chat_key) % 40 = 0)),
      brute AS (SELECT s.chat_key, min(b.start_ts) AS nxt FROM s JOIN {t} b ON b.user_key = s.user_key AND b.start_ts > s.end_ts GROUP BY s.chat_key)
      SELECT count(*) FILTER (WHERE s.next_start_ts IS DISTINCT FROM brute.nxt), count(*) FROM s LEFT JOIN brute USING (chat_key)""").fetchall()[0]
    print(("PASS" if bad[0] == 0 else "FAIL"), f"- next chat matches a plain re-computation ({bad[0]:,} wrong of {bad[1]:,} checked)")
    failed = failed or bad[0] > 0
    if failed:
        sys.exit("A check failed. Stopping.")

    print(con.sql(f"""
      SELECT count(*) AS chats, count(DISTINCT user_key) AS users,
             count(*) FILTER (WHERE has_followup) AS chats_with_7d_followup,
             count(*) FILTER (WHERE NOT has_followup) AS chats_left_out,
             round(100.0 * count(*) FILTER (WHERE NOT has_followup) / count(*), 2) AS pct_left_out
      FROM {t}""").df().to_string(index=False))
    print("first chats (one per user):")
    print(con.sql(f"""
      SELECT count(*) AS users, count(*) FILTER (WHERE has_followup) AS with_7d_followup,
             count(*) FILTER (WHERE NOT has_followup) AS left_out,
             count(*) FILTER (WHERE user_first_in_warmup) AS first_seen_in_warmup,
             count(*) FILTER (WHERE has_followup AND NOT user_first_in_warmup) AS followup_and_after_warmup,
             count(*) FILTER (WHERE user_is_heavy) AS heavy_users
      FROM {t} WHERE is_first_chat""").df().to_string(index=False))
    if suffix == "":
        print("\nData window and chat length (main key):")
        print(con.sql("SELECT data_start, data_end, warmup_end FROM retention.bounds").df().to_string(index=False))
        print(con.sql("""SELECT count(*) FILTER (WHERE epoch(end_ts)-epoch(start_ts) > 86400) AS chats_longer_than_1_day,
                                count(*) FILTER (WHERE epoch(end_ts)-epoch(start_ts) > 7*86400) AS chats_longer_than_7_days
                         FROM retention.chat_times""").df().to_string(index=False))
        print("\nGroup sizes for the main analysis population: ENGLISH first chats, 7 days of follow-up, with and without the warm-up users")
        for keep_warmup in (True, False):
            cond = "" if keep_warmup else "AND NOT user_first_in_warmup"
            print(f"  warm-up users {'kept' if keep_warmup else 'removed'}:")
            print(con.sql(f"""
              SELECT count(*) AS all_first_chats,
                     count(*) FILTER (WHERE flag_refusal) AS refusal,
                     count(*) FILTER (WHERE flag_pushback) AS pushback_strong,
                     count(*) FILTER (WHERE flag_any) AS any_failure,
                     count(*) FILTER (WHERE NOT flag_any) AS no_failure,
                     count(*) FILTER (WHERE NOT flag_any AND turns >= 2) AS no_failure_2plus_turns
              FROM {t} WHERE is_first_chat AND has_followup AND language = 'English' {cond}""").df().to_string(index=False))
        print("\nSanity number (not by flag): share of chats with a return within 7 days, among chats with 7 days of follow-up")
        print(con.sql(f"""SELECT round(100.0 * avg(returned_7d::INT), 1) AS all_chats_pct, round(100.0 * avg(returned_7d::INT) FILTER (WHERE is_first_chat), 1) AS first_chats_pct
                          FROM {t} WHERE has_followup""").df().to_string(index=False))
print("\nAll retention checks passed.")
