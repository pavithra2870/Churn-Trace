"""Step 5, round 2: build the fresh hand-check samples. LOCAL ONLY: holds chat text, never published.
Writes into data/handcheck_v2 (excluded from git):
  sheet_flagged_for_student.csv   : 50 flagged chats (25 refusal, 25 strong pushback), shuffled, blind. The student labels these.
  sheet_unflagged_for_claude.csv  : 100 chats with no main flag (50 one-turn, 50 two-plus turns). Claude labels these.
  key.csv                         : which chat is in which group (the student should not open it before labelling).
English chats only. Excludes every chat used in round 1. Fixed seed."""
import csv
import os
import random

import duckdb

SEED = 2024
con = duckdb.connect("data/churntrace.duckdb", read_only=True)
rng = random.Random(SEED)
taken = {int(r["chat_key"]) for r in csv.DictReader(open("data/handcheck/handcheck_key.csv"))}
print("round-1 chats excluded:", len(taken))


def draw(label, where, n):
    keys = [r[0] for r in con.execute(f"""
        SELECT f.chat_key FROM labels.chat_flags f JOIN labels.chat_flags_alt a USING (chat_key)
        WHERE f.language = 'English' AND {where} ORDER BY f.chat_key""").fetchall() if r[0] not in taken]
    pick = rng.sample(keys, min(n, len(keys)))
    taken.update(pick)
    print(f"{label}: {len(keys):,} eligible, took {len(pick)}")
    return [(label, k) for k in pick]


flagged = draw("refusal", "f.flag_refusal", 25) + draw("pushback_strong", "f.flag_pushback", 25)
unflagged = draw("unflagged_1_turn", "NOT f.flag_any AND NOT f.multi_turn", 50) + \
            draw("unflagged_2plus_turns", "NOT f.flag_any AND f.multi_turn", 50)
rng.shuffle(flagged)
rng.shuffle(unflagged)

MAX_MSGS, MAX_CHARS = 8, 500


def show(chat_key):
    msgs = con.execute("SELECT role, content FROM clean.turns WHERE chat_key = ? ORDER BY msg_index", [chat_key]).fetchall()
    out = []
    for role, text in msgs[:MAX_MSGS]:
        t = " ".join(text.split())
        out.append(f"[{role}] " + (t[:MAX_CHARS] + " ..." if len(t) > MAX_CHARS else t))
    if len(msgs) > MAX_MSGS:
        out.append(f"(+{len(msgs) - MAX_MSGS} more messages not shown)")
    return "\n".join(out)


os.makedirs("data/handcheck_v2", exist_ok=True)
head = ["sample_id", "chat_excerpt", "failure_type (refusal / pushback / other / none; comma if several)", "notes"]
key_rows = []
for fname, rows, start in [("sheet_flagged_for_student.csv", flagged, 1), ("sheet_unflagged_for_claude.csv", unflagged, 101)]:
    with open(f"data/handcheck_v2/{fname}", "w", newline="", encoding="utf-8-sig") as f:
        w = csv.writer(f)
        w.writerow(head)
        for i, (g, k) in enumerate(rows, start):
            w.writerow([i, show(k), "", ""])
            key_rows.append((i, k, g))
with open("data/handcheck_v2/key.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["sample_id", "chat_key", "group"])
    w.writerows(key_rows)
print("student sheet rows:", len(flagged), "| claude sheet rows:", len(unflagged))
