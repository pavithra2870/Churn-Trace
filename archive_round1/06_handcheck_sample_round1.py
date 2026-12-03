"""Step 5 (part 1): build the hand-check sample. LOCAL ONLY: it holds chat text and is never published.
Writes two files into data/handcheck (a folder that is excluded from git):
  - handcheck_sheet.csv : what you label. Blind: no flags, no group.
  - handcheck_key.csv   : which chat is in which group (do not open until you finish labelling).
English chats only. Fixed random seed, so the same sample comes out every run."""
import csv
import os
import random
import duckdb

SEED = 42
con = duckdb.connect("data/churntrace.duckdb", read_only=True)
rng = random.Random(SEED)
taken = set()


def draw(label, where, n):
    keys = [r[0] for r in con.execute(f"""
        SELECT f.chat_key FROM labels.chat_flags f JOIN labels.chat_flags_alt a USING (chat_key)
        WHERE f.language = 'English' AND {where} ORDER BY f.chat_key""").fetchall() if r[0] not in taken]
    pick = rng.sample(keys, min(n, len(keys)))
    taken.update(pick)
    print(f"{label}: {len(keys):,} eligible, took {len(pick)}")
    return [(label, k) for k in pick]


rows = []
rows += draw("refusal", "f.flag_refusal", 25)
rows += draw("repeat", "f.flag_repeat", 25)
rows += draw("pushback_strong", "f.flag_pushback AND a.pushback_strong_only", 25)
rows += draw("pushback_weak", "f.flag_pushback AND NOT a.pushback_strong_only", 25)
rows += draw("unflagged_1_turn", "NOT f.flag_any AND NOT f.multi_turn", 50)
rows += draw("unflagged_2plus_turns", "NOT f.flag_any AND f.multi_turn", 50)

rng.shuffle(rows)   # mix everything so the sheet is blind

MAX_MSGS, MAX_CHARS = 8, 500


def show(chat_key):
    msgs = con.execute("""SELECT role, content FROM clean.turns WHERE chat_key = ? ORDER BY msg_index""", [chat_key]).fetchall()
    out = []
    for role, text in msgs[:MAX_MSGS]:
        t = " ".join(text.split())
        out.append(f"[{role}] " + (t[:MAX_CHARS] + " ..." if len(t) > MAX_CHARS else t))
    if len(msgs) > MAX_MSGS:
        out.append(f"(+{len(msgs) - MAX_MSGS} more messages not shown)")
    return "\n".join(out)


os.makedirs("data/handcheck", exist_ok=True)
with open("data/handcheck/handcheck_sheet.csv", "w", newline="", encoding="utf-8-sig") as f:
    w = csv.writer(f)
    w.writerow(["sample_id", "chat_excerpt", "failure_type (refusal / repeat / pushback / other / none; comma if several)", "notes"])
    for i, (_, k) in enumerate(rows, 1):
        w.writerow([i, show(k), "", ""])
with open("data/handcheck/handcheck_key.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["sample_id", "chat_key", "group"])
    for i, (g, k) in enumerate(rows, 1):
        w.writerow([i, k, g])
print("rows in sheet:", len(rows))
