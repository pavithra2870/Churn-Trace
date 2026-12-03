"""Step 7 (part 1): export small analysis tables for R. No chat text. User keys become plain numbers.
Writes into data/analysis (excluded from git). English chats only, with a full 7 days of follow-up."""
import duckdb

con = duckdb.connect("data/churntrace.duckdb", read_only=True)
cols = """
  dense_rank() OVER (ORDER BY r.user_key) AS user_id,
  r.week_start, r.model, r.turns, r.prior_chats,
  r.flag_refusal::INT AS flag_refusal, r.flag_pushback::INT AS flag_pushback, r.flag_any::INT AS flag_any,
  a.refusal_any_length::INT AS refusal_any_length, a.pushback_weak_only::INT AS pushback_weak_only,
  r.user_first_in_warmup::INT AS user_first_in_warmup, r.user_is_heavy::INT AS user_is_heavy,
  r.returned_7d::INT AS returned_7d, r.returned_any::INT AS returned_any, r.days_observed"""

for name, suffix, only_first in [("first_main", "", True), ("first_ip_only", "_ip_only", True),
                                 ("first_ip_ua_lang", "_ip_ua_lang", True), ("all_main", "", False)]:
    where = "r.language = 'English' AND r.has_followup" + (" AND r.is_first_chat" if only_first else "")
    out = f"data/analysis/{name}.csv"
    con.execute(f"""COPY (SELECT {cols} FROM retention.chat_returns{suffix} r JOIN labels.chat_flags_alt a USING (chat_key)
                    WHERE {where} ORDER BY r.user_key, r.start_ts) TO '{out}' (HEADER, DELIMITER ',')""")
    n = con.execute(f"SELECT count(*) FROM read_csv('{out}')").fetchall()[0][0]
    print(f"{out}: {n:,} rows")
