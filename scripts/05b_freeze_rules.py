"""Freeze the failure rules (round 2): copy the phrase lists and write their fingerprints.
After this, 05_flags.py refuses to run if a list was changed. There is no third round."""
import datetime
import hashlib
import os
import shutil

os.makedirs("config/frozen", exist_ok=True)
lines = []
for name in ["refusal_phrases.csv", "pushback_phrases.csv"]:
    shutil.copy(f"config/{name}", f"config/frozen/{name}")
    h = hashlib.sha256(open(f"config/{name}", "rb").read()).hexdigest()
    lines.append(f"{name} {h}")
open("config/frozen/fingerprints.txt", "w").write("\n".join(lines) + "\n")

open("config/frozen/rules.txt", "w", encoding="utf-8").write(f"""FROZEN FAILURE RULES, ROUND 2 (frozen {datetime.date.today()})
Text is lower-cased, apostrophes removed, other punctuation turned into spaces, spaces squeezed.
Phrases are matched as whole words. English phrase lists only.

Refusal : a phrase from the refusal list appears in the first 300 characters of the FIRST assistant reply,
          and that whole reply is 300 characters or shorter.
Pushback: a STRONG phrase from the pushback list appears in the first 300 characters of a user message after the first
          (chats with 2+ turns only).
Any failure: Refusal or Pushback.
Repeat is dropped.

Side checks only (never the main analysis): weak pushback phrases, refusal without the length rule,
refusal in any reply, wider window (5000 characters).
A flag stays in the main analysis only if at least 70% of its hand-checked hits are right.
This is the last revision round. A flag under 70% becomes a side check.
Labelling in round 2: the student labels the flagged chats, Claude labels the unflagged sample.
""")
print("frozen:", *lines, sep="\n")
