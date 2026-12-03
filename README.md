# ChurnTrace

**Do people stop coming back to an AI chatbot after it gives them a bad answer?** A retention study on 838,000 real chats, built as a repeatable data pipeline: DuckDB and SQL for cleaning, rule-based failure labels, R for the statistics, and one static report page.

**Report:** https://pavithra2870.github.io/Churn-Trace/

## The answer in four lines

- After a **refusal** in a person's first chat, 27% came back within 7 days, against 39% when no failure was flagged. After adjusting, the gap is about 10 points (range 8 to 13).
- After **strong pushback** (the user telling the bot it was wrong), the data cannot say: only 103 chats, so the range runs from a 15-point drop to a 4-point rise.
- Using all chats instead of first chats, the refusal gap shrinks to about 2 points at 7 days. The report explains why and shows both.
- This is association, not cause.

## What I built

- **Data:** WildChat-1M, real conversations with a free ChatGPT-based chatbot (public version, toxic chats removed, licence ODC-BY, from Allen AI).
- **Pipeline:** raw data loaded untouched into a local DuckDB database; SQL builds clean tables for chats, messages and users; automatic checks stop the run if something looks wrong; retention tables record who came back and when.
- **Failure labels:** plain, readable rules on wording (a refusal phrase in a short first reply; strong "that's wrong"-style pushback). No model sits inside the pipeline.
- **Statistics (R):** return rates with 95% ranges, survival curves for time until the next chat, and models that adjust for chatbot model, chat length and week.
- **Study design:** the main result uses each person's **first chat only**, so everyone starts with the same history. Heavy users hit more failures just because they chat more, and they also come back more; looking at all chats would mix that up. The all-chats design, adjusted for earlier chats, is shown beside it.

![Pipeline from raw data to report](output/figures/pipeline.svg)

![How the tables connect](output/figures/data_model.svg)

## Results

All results are English-only first chats unless stated, with people first seen in the opening four weeks removed and a full 7 days of follow-up. Ranges are 95%.

### A. Data and cleaning

![From every chat to the groups compared](output/figures/funnel.svg)

| Item | Value |
|---|---|
| Date range | 9 April 2023 to 29 April 2024 |
| Conversations loaded | 837,989 |
| Removed: exact duplicates (same chat id, IP, browser and second) | 17 |
| Conversations kept | 837,972 (478,498 in English) |
| Estimated users (IP plus browser) | 229,017 |
| Users with 7 days of follow-up | 225,211 |
| In the main comparison (English, after the warm-up) | 102,565 |
| Left out: first chats in other languages | 103,742 (excluded from both groups, not counted as "no failure") |

### B. Label quality (labelled sample)

| Flag | Right when it fires | 95% range | Real failures it misses |
|---|---|---|---|
| Refusal | 23 of 25 (92%) | 75% to 98% | see below |
| Strong pushback | 19 of 25 (76%) | 57% to 89% | see below |
| Both flags together | n/a | n/a | about 90% (rough range 83% to 94%) |

In a sample of chats with no flag, about 1 in 50 one-turn chats and about 1 in 5 longer chats held a real failure, mostly soft refusals with no keyword. The flags may therefore understate the gap. Samples are small.

### C. Main result: first chats only

![What counts as came back](output/figures/timeline.svg)

| Group | Chats | Came back within 7 days | 95% range |
|---|---|---|---|
| No failure flagged | 101,264 | 38.7% | 38.4% to 39.0% |
| Refusal | 1,199 | 27.0% | 24.6% to 29.6% |
| No failure flagged, 2+ turns only | 42,081 | 37.1% | 36.7% to 37.6% |
| Strong pushback (2+ turns) | 103 | 35.9% | 27.3% to 45.5% |
| Repeat | dropped after the first hand check (right 44% of the time) | | |
| Any failure (robustness check) | 1,301 | 27.7% | 25.3% to 30.2% |

Gap after adjusting for model, length and week: refusal **-10.3 points** (-12.9 to -7.8); strong pushback **-5.6 points** (-14.9 to +3.7), which is no clear result.

### D. Time until the next chat

| Comparison | Share back by day 7 | Speed of coming back (hazard ratio, adjusted) |
|---|---|---|
| Refusal vs no failure flagged | 27.0% vs 38.7% | 0.68 (0.62 to 0.76), slower |
| Strong pushback vs no failure flagged | 35.9% vs 37.1% | 0.91 (0.67 to 1.23), no clear difference |

The refusal curve is below the no-failure curve from the first day and stays there.

### E. What to fix first

**Refusals.** They are the only failure type with a clear gap (about 10 fewer returns per 100) and about 1.2% of first chats had one. Strong pushback cannot be ranked until there are more chats.

## What the data cannot tell us

- It cannot show that a failure **caused** anyone to leave. People who hit failures may differ in ways we cannot see.
- A "user" is an estimate: a scrambled IP plus browser details. One key can be several people, and one person can have several keys.
- The failure labels are rules. They miss most real failures, and their accuracy rests on a small labelled sample.
- Only English is analysed, because the rules are written in English.
- It is one free chatbot over about 13 months, from people who chose to use it. It does not represent all AI users, and the data may not start at the launch.
- Strong pushback has only 103 first chats, so its range is wide.

## How I worked

My first failure rules were too loose. One hedge phrase made up most of the refusal flag, and in a first hand check every flag was right less than 70% of the time. I allowed myself one round of fixes, tested the new rules on fresh chats, and dropped the Repeat flag. I did not look at any return rate until the rules were final.

The two study designs disagreed about refusals. I kept the first-chat design as the main result and showed both.
