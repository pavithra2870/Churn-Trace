"""Freeze the failure rules: copy the phrase lists and write their fingerprints.
After this, 05_flags.py refuses to run if a list was changed. To change a rule on purpose,
delete the frozen folder, edit, rerun the flags, and record when and why in learnings.md."""
import hashlib
import os
import shutil
import datetime

os.makedirs("config/frozen", exist_ok=True)
lines = []
for name in ["refusal_phrases.csv", "pushback_phrases.csv"]:
    shutil.copy(f"config/{name}", f"config/frozen/{name}")
    h = hashlib.sha256(open(f"config/{name}", "rb").read()).hexdigest()
    lines.append(f"{name} {h}")
open("config/frozen/fingerprints.txt", "w").write("\n".join(lines) + "\n")

open("config/frozen/rules.txt", "w", encoding="utf-8").write(f"""FROZEN FAILURE RULES (frozen {datetime.date.today()})
Text is lower-cased, apostrophes removed, other punctuation turned into spaces, spaces squeezed.
Phrases are matched as whole words. English phrase lists only.

Refusal : a phrase from the refusal list appears in the first 300 characters of the FIRST assistant reply.
Pushback: a phrase from the pushback list appears in the first 300 characters of a user message after the first
          (chats with 2+ turns only). Tagged strong or weak by phrase.
Repeat  : a user message is the same as the user message before it, after removing case and punctuation
          (chats with 2+ turns only).
Any failure: at least one of the three.

Side checks only (never the main analysis): refusal in any reply, wider window (5000 characters),
strong-phrases-only versions, and the looser repeat rule (80% word overlap).
Main analysis use: a flag counts only if at least 70% of its hand-checked hits are agreed.
""")
print("frozen:", *lines, sep="\n")
