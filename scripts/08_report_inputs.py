"""Step 8: collect the small numbers the report needs (counts and rates only, no chat text, no user keys).
Writes three files into output/results:
  report_inputs.csv   data and cleaning numbers (results A) and group sizes
  handcheck_summary.csv  flag accuracy from the hand check (labelled by models) and the share of real failures the flags catch
  timing_check.csv    EXPLORATORY: how fast people start a new chat after a refusal (not in the written plan)
"""
import numpy as np
import pandas as pd
import duckdb

con = duckdb.connect("data/churntrace.duckdb", read_only=True)
OUT = "output/results/"


def wilson(k, n, z=1.96):
    p = k / n
    d = 1 + z * z / n
    c = p + z * z / (2 * n)
    h = z * np.sqrt(p * (1 - p) / n + z * z / (4 * n * n))
    return (c - h) / d, (c + h) / d


# ---------- A. data and cleaning ----------
q = lambda sql: con.execute(sql).fetchall()[0]
raw_rows = q("SELECT count(*) FROM raw.wildchat")[0]
log = con.execute("SELECT rule_no, rule, rows_removed FROM clean.cleaning_log ORDER BY rule_no").fetchall()
start, end = q("SELECT strftime(data_start AT TIME ZONE 'UTC', '%Y-%m-%d'), strftime(data_end AT TIME ZONE 'UTC', '%Y-%m-%d') FROM retention.bounds")
chats = q("SELECT count(*) FROM clean.chats")[0]
english = q("SELECT count(*) FROM clean.chats WHERE language = 'English'")[0]
users = q("SELECT count(DISTINCT user_key) FROM retention.chat_returns")[0]
first_followup = q("SELECT count(*) FROM retention.chat_returns WHERE is_first_chat AND has_followup")[0]
first_all = q("SELECT count(*) FROM retention.chat_returns WHERE is_first_chat")[0]
pop = q("""SELECT count(*) FILTER (WHERE language = 'English'), count(*) FILTER (WHERE language <> 'English')
           FROM retention.chat_returns WHERE is_first_chat AND has_followup AND NOT user_first_in_warmup""")
warm = q("SELECT count(*) FROM retention.chat_returns WHERE is_first_chat AND has_followup AND user_first_in_warmup")[0]
n_ref, n_pb_only, n_any = q("""SELECT count(*) FILTER (WHERE flag_refusal), count(*) FILTER (WHERE flag_pushback AND NOT flag_refusal),
                               count(*) FILTER (WHERE flag_any) FROM retention.chat_returns WHERE language = 'English'""")
rows = [("data_start", start), ("data_end", end), ("raw_rows", raw_rows)]
rows += [(f"removed_rule_{r}", f"{name}|{n}") for r, name, n in log]
rows += [("chats_after_cleaning", chats), ("english_chats", english), ("estimated_users_main_key", users),
         ("first_chats_all", first_all), ("users_with_7d_followup", first_followup),
         ("followup_users_in_warmup_removed", warm),
         ("main_population_english", pop[0]), ("main_population_excluded_non_english", pop[1]),
         ("english_chats_refusal_flag", n_ref), ("english_chats_pushback_only_flag", n_pb_only), ("english_chats_any_flag", n_any)]
pd.DataFrame(rows, columns=["item", "value"]).to_csv(OUT + "report_inputs.csv", index=False)

# ---------- B. hand check (labelled by models) ----------
key = pd.read_csv("data/handcheck_v2/key.csv")
fl = pd.read_csv("data/handcheck_v2/sheet_flagged_for_student.csv")
fl.columns = ["sample_id", "excerpt", "label", "notes"]
fl = fl.drop(columns=["excerpt", "notes"]).merge(key, on="sample_id")  # chat text dropped at once
un = pd.read_csv("data/handcheck_v2/labels_unflagged_by_claude.csv")[["sample_id", "failure_type"]].merge(key, on="sample_id")
hits = {  # right when it fires = the model label contains the flag's own failure type
    "Refusal": fl[fl.group == "refusal"].label.str.contains("refusal").sum(),
    "Strong pushback": fl[fl.group == "pushback_strong"].label.str.contains("pushback").sum(),
}
n_each = 25
hc = []
for name, k in hits.items():
    lo, hi = wilson(int(k), n_each)
    hc.append((name, int(k), n_each, 100 * k / n_each, 100 * lo, 100 * hi))

# share of real failures the flags catch (rough, English chats): Beta draws for every sampled rate
rng = np.random.default_rng(2024)
D = 20000
beta = lambda k, n: rng.beta(k + 0.5, n - k + 0.5, D)
miss1 = int((un[un.group == "unflagged_1_turn"].failure_type != "none").sum())
miss2 = int((un[un.group == "unflagged_2plus_turns"].failure_type != "none").sum())
unfl = con.execute("""SELECT (c.turns >= 2) AS two_plus, count(*) FROM clean.chats c JOIN labels.chat_flags f USING (chat_key)
                      WHERE c.language = 'English' AND NOT f.flag_any GROUP BY 1""").fetchall()
n_unfl = {bool(a): b for a, b in unfl}
missed = beta(miss1, 50) * n_unfl[False] + beta(miss2, 50) * n_unfl[True]
caught = beta(hits["Refusal"], n_each) * n_ref + beta(hits["Strong pushback"], n_each) * n_pb_only
share = caught / (caught + missed)
catch = (100 * np.median(share), 100 * np.percentile(share, 2.5), 100 * np.percentile(share, 97.5))
pd.DataFrame(hc, columns=["flag", "right", "of", "right_pct", "lo", "hi"]).assign(
    missed_1turn=miss1, missed_2plus=miss2, catch_pct=catch[0], catch_lo=catch[1], catch_hi=catch[2],
    labelled_by="models").to_csv(OUT + "handcheck_summary.csv", index=False)

# ---------- C. EXPLORATORY timing check ----------
rows = []
for design, path in [("first chats", "data/analysis/first_main.csv"), ("all chats", "data/analysis/all_main.csv")]:
    d = pd.read_csv(path)
    if design == "first chats":          # same population as the main comparison; the all-chats design keeps warm-up users, as in step 7
        d = d[d.user_first_in_warmup == 0]
    for name, grp in [("Refusal", d[d.flag_refusal == 1]), ("No failure", d[d.flag_any == 0])]:
        hrs = grp.days_observed * 24
        rows.append((design, name, len(grp), 100 * ((grp.returned_any == 1) & (hrs <= 1)).mean(),
                     100 * ((grp.returned_any == 1) & (hrs <= 24)).mean(), 100 * grp.returned_7d.mean()))
pd.DataFrame(rows, columns=["design", "group", "chats", "within_1h_pct", "within_1d_pct", "within_7d_pct"]).to_csv(
    OUT + "timing_check.csv", index=False)

print(pd.read_csv(OUT + "report_inputs.csv").to_string(index=False))
print(pd.read_csv(OUT + "handcheck_summary.csv").to_string(index=False))
print(pd.read_csv(OUT + "timing_check.csv").round(1).to_string(index=False))
