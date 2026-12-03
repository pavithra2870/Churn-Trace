"""Step 8: draw three plain SVG diagrams (data model, one user's timeline, row-by-row funnel).
Numbers are read from the result tables, so the funnel always matches the report. No chat text."""
import csv

OUT = "output/figures/"
INK, MUTED, LINE, CARD, BG = "#1A1917", "#6E6A61", "#DCD6C8", "#FAF8F3", "#F4F1EA"
PINE, RUST, OCHRE, OX = "#1E4D3B", "#C85A32", "#D49B35", "#9E2A2B"
SERIF, SANS, MONO = "Besley,Georgia,serif", "'IBM Plex Sans',Arial,sans-serif", "'IBM Plex Mono',Consolas,monospace"

inp = {r["item"]: r["value"] for r in csv.DictReader(open("output/results/report_inputs.csv"))}
res = {r["id"]: r for r in csv.DictReader(open("output/results/step7_all_results.csv"))}
n = lambda x: f"{int(float(x)):,}"


def svg(w, h, body, label):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" role="img" aria-label="{label}">'
            '<defs><marker id="a" markerWidth="10" markerHeight="8" refX="9" refY="4" orient="auto"><path d="M0,0 L10,4 L0,8 z" fill="#6E6A61"/></marker></defs>'
            f'<rect width="{w}" height="{h}" fill="{BG}"/>' + "".join(body) + "</svg>")


def text(x, y, s, size=13, fill=INK, font=SANS, weight=400, anchor="start"):
    return f'<text x="{x}" y="{y}" font-family="{font}" font-size="{size}" font-weight="{weight}" fill="{fill}" text-anchor="{anchor}">{s}</text>'


# ---------------------------------------------------------------- 1. data model
def data_model():
    b = [text(20, 26, "How the tables connect", 17, INK, SERIF, 600)]
    tables = {  # name: (x, y, colour, columns)
        "raw.wildchat": (20, 60, MUTED, ["untouched copy of the data", "never edited"]),
        "clean.chats": (270, 60, PINE, ["chat_key  (one row per chat)", "user_key", "language, model, turns"]),
        "clean.turns": (270, 215, PINE, ["chat_key  (one row per message)", "msg_ts, role, msg_index", "content (never published)"]),
        "clean.users": (540, 60, PINE, ["user_key  (one row per user)", "first_seen, last_seen", "is_heavy, first_seen_in_warmup"]),
        "labels.chat_flags": (540, 215, RUST, ["chat_key", "flag_refusal", "flag_pushback, flag_any"]),
        "retention.chat_returns": (790, 130, OCHRE, ["chat_key, user_key", "start_ts, end_ts, is_first_chat", "returned_7d, hours_to_return"]),
    }
    bw, bh = 215, 112
    for name, (x, y, c, cols) in tables.items():
        w = 290 if name.startswith("retention") else bw
        b.append(f'<rect x="{x}" y="{y}" width="{w}" height="{bh}" rx="6" fill="{CARD}" stroke="{LINE}"/>')
        b.append(f'<rect x="{x}" y="{y}" width="{w}" height="30" rx="6" fill="{c}"/><rect x="{x}" y="{y+20}" width="{w}" height="10" fill="{c}"/>')
        b.append(text(x + 12, y + 20, name, 13, CARD, MONO, 500))
        for i, col in enumerate(cols):
            b.append(text(x + 12, y + 54 + i * 21, col, 12, INK if i == 0 else MUTED, MONO))
    ln = lambda x1, y1, x2, y2, lab, lx, ly: b.append(
        f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{MUTED}" stroke-width="1.5" marker-end="url(#a)"/>' + text(lx, ly, lab, 11, MUTED, SANS, 400, "middle"))
    ln(235, 110, 266, 110, "cleaned", 250, 100)
    ln(485, 110, 536, 110, "user_key", 510, 100)
    ln(378, 175, 378, 211, "chat_key", 378, 195)
    ln(485, 270, 536, 270, "reads", 510, 260)
    ln(755, 270, 826, 245, "", 0, 0)
    ln(755, 110, 826, 128, "", 0, 0)
    b.append(text(20, 372, "A user key is an estimate: scrambled IP address plus browser details. The retention table combines chats, users and flags.", 12, MUTED))
    return svg(1100, 388, b, "Data model: raw table, cleaned chats, turns and users, failure flags, retention table")


# ---------------------------------------------------------------- 2. timeline
def timeline():
    b = [text(20, 26, "What counts as \"came back\"", 17, INK, SERIF, 600)]
    x0, scale = 250, 62  # px per day
    day = lambda d: x0 + d * scale
    lanes = [("A", "Came back", PINE, 80), ("B", "Did not come back", OX, 190), ("C", "Left out of the study", MUTED, 300)]
    for key, name, c, y in lanes:
        b.append(f'<rect x="20" y="{y-38}" width="1060" height="100" rx="6" fill="{CARD}" stroke="{LINE}"/>')
        b.append(text(34, y - 12, name, 15, c, SERIF, 600))
    # chat bar (the chat being looked at): starts day 0 (first message), ends day 1 (last message)
    for key, name, c, y in lanes:
        endd = 1
        b.append(f'<rect x="{day(0)}" y="{y-10}" width="{(endd)*scale}" height="22" rx="4" fill="{INK}"/>')
        b.append(text(day(0) - 8, y + 5, "this chat", 12, MUTED, SANS, 400, "end"))
    # 7-day window after chat end
    b.append(f'<rect x="{day(1)}" y="{80-12}" width="{7*scale}" height="26" fill="{PINE}" opacity="0.14"/>')
    b.append(f'<rect x="{day(1)}" y="{190-12}" width="{7*scale}" height="26" fill="{OX}" opacity="0.12"/>')
    b.append(f'<rect x="{day(1)}" y="{300-12}" width="{3*scale}" height="26" fill="{MUTED}" opacity="0.18"/>')
    # lane A: new chat on day 4
    b.append(f'<rect x="{day(4)}" y="{80-10}" width="{1.3*scale}" height="22" rx="4" fill="{PINE}"/>')
    b.append(text(day(4) + 0.65 * scale, 80 + 34, "new chat starts on day 3 after the end", 12, PINE, SANS, 500, "middle"))
    # lane B: next chat on day 10 (outside window)
    b.append(f'<rect x="{day(10)}" y="{190-10}" width="{1.3*scale}" height="22" rx="4" fill="{MUTED}"/>')
    b.append(text(day(10) + 0.65 * scale, 190 + 34, "next chat on day 9: too late", 12, OX, SANS, 500, "middle"))
    b.append(text(day(1) + 3.5 * scale, 190 + 34, "nothing for 7 days", 12, OX, SANS, 500, "middle"))
    # lane C: data ends
    b.append(f'<line x1="{day(4)}" y1="{300-34}" x2="{day(4)}" y2="{300+50}" stroke="{OX}" stroke-width="2" stroke-dasharray="5 4"/>')
    b.append(text(day(4) + 8, 300 - 20, "data ends", 12, OX, SANS, 600))
    b.append(text(day(1) + 1.5 * scale, 300 + 34, "less than 7 days left to watch", 12, MUTED, SANS, 500, "middle"))
    # axis labels
    b.append(text(day(0), 396, "first message", 12, MUTED, SANS, 400, "middle"))
    b.append(text(day(1), 396, "last message: the chat ends", 12, MUTED, SANS, 400, "start"))
    b.append(text(day(8), 396, "7 days after the end", 12, MUTED, SANS, 400, "middle"))
    for d in (0, 1, 8):
        b.append(f'<line x1="{day(d)}" y1="372" x2="{day(d)}" y2="384" stroke="{MUTED}"/>')
    b.append(text(20, 430, "A new chat that starts in the same second as the end does not count; it must start after it. Chats too close to the end of the data are left out and counted.", 12, MUTED))
    b.append(text(20, 450, "Same person = same user key (an estimate: scrambled IP plus browser).", 12, MUTED))
    return svg(1100, 466, b, "Timeline: a chat, its 7-day window, and three outcomes: came back, did not come back, left out")


# ---------------------------------------------------------------- 3. funnel
def funnel():
    chats = int(inp["chats_after_cleaning"]); raw = int(inp["raw_rows"])
    steps = [
        ("All chats after cleaning", chats, f"{n(raw)} loaded, {raw-chats:,} exact duplicates removed"),
        ("First chat of each user", int(inp["first_chats_all"]), f"{chats-int(inp['first_chats_all']):,} later chats are not used in the main design"),
        ("With a full 7 days of follow-up", int(inp["users_with_7d_followup"]), f"{int(inp['first_chats_all'])-int(inp['users_with_7d_followup']):,} too close to the end of the data"),
        ("After the 4-week warm-up", int(inp["users_with_7d_followup"]) - int(inp["followup_users_in_warmup_removed"]), f"{int(inp['followup_users_in_warmup_removed']):,} users first seen in the opening weeks"),
        ("English only: the main comparison", int(inp["main_population_english"]), f"{int(inp['main_population_excluded_non_english']):,} other-language chats left out of both groups"),
    ]
    b = [text(20, 26, "From every chat to the groups we compare", 17, INK, SERIF, 600)]
    maxw, x0, y = 520, 290, 56
    for i, (lab, v, note) in enumerate(steps):
        w = max(6, maxw * v / chats)
        b.append(text(20, y + 17, lab, 13, INK, SANS, 500))
        b.append(f'<rect x="{x0}" y="{y}" width="{w:.1f}" height="26" rx="3" fill="{PINE}" opacity="{1 - i*0.12:.2f}"/>')
        b.append(text(x0 + w + 8, y + 18, f"{v:,}", 13, INK, MONO, 500))
        b.append(text(x0, y + 44, note, 12, MUTED))
        y += 66
    # final split
    y += 4
    b.append(text(20, y + 6, "Compared groups", 13, INK, SANS, 600))
    m1, m2 = res["M1"], res["M2"]
    boxes = [("No failure flagged", m1["n_comparison"], PINE), ("Refusal", m1["n_group"], OX),
             ("No failure, 2+ turns", m2["n_comparison"], PINE), ("Strong pushback", m2["n_group"], OX)]
    x = 20
    for k, (lab, v, c) in enumerate(boxes):
        b.append(f'<rect x="{x}" y="{y+20}" width="250" height="58" rx="6" fill="{CARD}" stroke="{c}" stroke-width="1.6"/>')
        b.append(text(x + 14, y + 44, lab, 13, c, SANS, 600))
        b.append(text(x + 14, y + 66, n(v) + " chats", 14, INK, MONO, 500))
        x += 265
    b.append(text(20, y + 106, "Refusal is compared with no failure; strong pushback is compared with no failure among chats of 2 or more turns.", 12, MUTED))
    return svg(1100, y + 126, b, "Funnel from all chats to the groups compared")


for name, fn in [("data_model", data_model), ("timeline", timeline), ("funnel", funnel)]:
    open(OUT + name + ".svg", "w", encoding="utf-8").write(fn())
    print("wrote", OUT + name + ".svg")
