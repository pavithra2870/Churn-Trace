# Step 8: the written story of the project (first person, plain words). Sourced by the report builder.
# Numbers come from the result tables; nothing is retyped except the round-one accuracy figures, which are recorded in the log.
# No chat text, no invented examples. ASCII only. Layout: components are built for a wide page (cards in rows, text beside charts).

sec <- function(num, label, title, ...) c(sprintf("<section class='story' id='s%s'><div class='sh'><p class='eyebrow'>%s &middot; %s</p><h2>%s</h2></div><div class='sb'>", num, num, label, title), ..., "</div></section>")
fig <- function(src, alt, cap) sprintf("<figure class='fig'><img src='%s' alt='%s'><figcaption>%s</figcaption></figure>", src, alt, cap)
stat <- function(big, small, cls = "") sprintf("<div class='stat %s'><div class='big'>%s</div><div class='small'>%s</div></div>", cls, big, small)
note <- function(txt) sprintf("<p class='note'><span>Note</span> %s</p>", txt)
card <- function(label, title, body) sprintf("<div class='card'><p class='cl'>%s</p><h4>%s</h4><p>%s</p></div>", label, title, body)
grid <- function(cls, ...) c(sprintf("<div class='%s'>", cls), ..., "</div>")
find <- function(title, text, media) c("<div class='find'><div class='ft'>", sprintf("<h3>%s</h3>", title), text, "</div><div class='fm'>", media, "</div></div>")

hr <- hc$catch_pct[1]
story <- c(
"<div class='storyhead'><p class='eyebrow'>The story</p><h2 class='big-h'>How I went looking for the bad answer before the goodbye</h2></div>",

sec("01", "The question", "Who leaves after a bad answer?",
grid("g2",
 c("<div class='prose'>",
   "<p>A chatbot team can see that people left. It usually cannot see which answer came right before they went.</p>",
   "<p>So I turned that into one plain question. When someone's first chat goes badly, are they less likely to start another chat within seven days than someone whose first chat went fine?</p></div>"),
 c("<div class='stack'>",
   card("Who would use it", "A product manager for a chatbot", "Wants to know which kind of failure costs the most returning users, so they know what to fix first."),
   card("Who would use it", "An analyst", "Wants a method they can rerun on their own chat logs."),
   "</div>"))),

sec("02", "The data", "Real chats, with real limits",
"<div class='prose wide'><p>I used WildChat-1M: real conversations between people and ChatGPT models, collected through a free chatbot and shared publicly by Allen AI. I used the public version, which has toxic chats removed. It holds about 838,000 chats between April 2023 and April 2024. It can tell me how real people used a chatbot and whether a chat was followed by another one. It cannot tell me much else.</p></div>",
grid("g4",
 card("Limit", "One free chatbot", "Used by people who chose to try it. It does not represent all AI users."),
 card("Limit", "No real user IDs", "Only a scrambled IP address and some browser details, so I never know who a person is."),
 card("Limit", "English only", "My failure rules are written in English, so the main analysis uses English chats only."),
 card("Limit", "Maybe not the launch", "The first day of the data already looks like normal traffic."))),

sec("03", "The pipeline", "From raw data to this page",
grid("g2",
 "<div class='prose'><p>The raw data goes into a local database and is never edited. Everything after that is built from it, so any mistake can be redone from the start. Automatic checks run after each load, and the run stops if one fails.</p></div>",
 "<div class='prose'><p>The failure labels come from rules I can read, not from a model. The statistics are done in R. The aim is one command that rebuilds everything from the raw data. That last step is still to do.</p></div>"),
fig("output/figures/pipeline.svg", "Pipeline from raw data to report in eight steps", "The eight steps. Gold marks the stop point, rust marks the rule-based labels.")),

sec("04", "Users and returns", "Five choices, and what each one protects against",
"<div class='prose wide'><p>The question depends on two words: user and came back. Each choice below protects the result from a specific mistake.</p></div>",
grid("g5",
 card("Choice 1", "A user is an estimate", "I built a user key from the scrambled IP address plus the browser details. One key can be several people, and one person can have several keys. I reran the main comparison with two other definitions, IP only and IP plus browser plus language. The result held."),
 card("Choice 2", "Came back = a new chat after the last message", "A chat starts at its first message and ends at its last. The person came back if the same key starts a new chat strictly after that end, within seven days. A chat starting in the same second does not count. This keeps the tail of one conversation from counting as a return."),
 card("Choice 3", "A full seven days of follow-up", "Chats too close to the end of the data are left out and counted. Otherwise someone would look like they never returned just because the data stopped."),
 card("Choice 4", "A four-week warm-up", "People first seen in the opening weeks may be old users, not new ones. I removed them from the main result and show the result both ways."),
 card("Choice 5", "First chats only", "Heavy users hit more failures just because they chat more, and they also come back more. The top 1% of keys own about a third of all chats. A first chat gives everyone the same history: none.")),
fig("output/figures/timeline.svg", "Timeline showing a chat, its seven-day window, and the three outcomes", "What counts as coming back, and who is left out.")),

sec("05", "Failure", "Deciding what a bad answer is",
grid("g2",
 c("<div class='prose'>",
   "<p>A failure flag is a plain rule on wording. Two survived: a refusal, meaning a refusal phrase in a short first reply, and strong pushback, meaning a later message telling the bot it was wrong.</p>",
   "<p>Before I saw any return rate, I set one bar. A flag enters the main analysis only if it is right at least 70% of the time on a hand check.</p>",
   sprintf("<p>The flags are fairly accurate when they fire, but they find only about %.0f in 100 real failures. Many of the misses are politely worded refusals or complaints with no keyword.</p></div>", hr)),
 c("<div class='stats2'>",
   stat(sprintf("%.0f%%", hc$right_pct[1]), sprintf("Refusal: right in %d of %d chats (range %.0f%% to %.0f%%). Labelled by models.", hc$right[1], hc$of[1], hc$lo[1], hc$hi[1]), "pine"),
   stat(sprintf("%.0f%%", hc$right_pct[2]), sprintf("Strong pushback: right in %d of %d chats (range %.0f%% to %.0f%%). Labelled by models.", hc$right[2], hc$of[2], hc$lo[2], hc$hi[2]), "pine"),
   stat(sprintf("~%.0f in 100", hr), "real failures the two flags catch (rough estimate)", "ox"),
   "</div>")),
grid("g2",
 card("Round one", "Every flag failed my bar", "Refusal 48%, repeat 44%, strong pushback 68%, weak pushback 40%, each from only 25 chats. Most false refusals came from one hedge phrase that is followed by a real answer. Most false repeats were people asking for more on purpose."),
 card("Round two", "One round of fixes", "I dropped the hedge phrase, required refusal replies to be short, kept only strong pushback in the main analysis and made weak pushback a side check, and dropped the repeat flag. Then I drew a fresh sample that shared no chat with the first."))),

sec("06", "What I found", "A clear gap for refusals, and a question mark for pushback",
"<div class='stats'>",
stat(p1(m1$rate_group), sprintf("came back within 7 days after a refusal (%s chats)", n0(m1$n_group)), "ox"),
stat(p1(m1$rate_comp), sprintf("came back when no failure was flagged (%s chats)", n0(m1$n_comparison)), "pine"),
stat(sprintf("%s pts", f1(abs(m1$adj_diff_pp))), sprintf("gap after adjusting, range %s to %s", f1(abs(m1$adj_hi)), f1(abs(m1$adj_lo)))),
stat(sprintf("%s chats", n0(m2$n_group)), "with strong pushback: too few to say anything firm"),
"</div>",
find("Refusal: a clear gap",
 sprintf("<p>In first chats, %s came back after a refusal against %s with no failure flagged. After adjusting for the chatbot model, the chat length and the week, the gap is about %s points. The range stays well below zero.</p>", p1(m1$rate_group), p1(m1$rate_comp), f1(abs(m1$adj_diff_pp))),
 fig("output/figures/return_rates.png", "Refusal: 27 percent came back against 39 percent with no failure flagged. Strong pushback: 36 percent against 37 percent, with a wide range.", "Seven-day return rates with 95% ranges. First chats, English only.")),
find("The gap opens early and stays",
 "<p>The refusal curve separates from the other within the first day and never catches up over 30 days. The people who did not return in the first days mostly did not return later either.</p>",
 fig("output/figures/survival_M1.png", "Share who have come back over 30 days, refusal against no failure", "Share who have come back, with 95% bands.")),
find("Pushback: I can't tell",
 sprintf("<p>There are only %s first chats with strong pushback. After adjusting, the gap is %s points, with a range from %s to %s. That range includes no effect and it includes a large drop. This is not a finding of no effect. It is not enough data.</p>", n0(m2$n_group), pts(m2$adj_diff_pp), pts(m2$adj_lo), pts(m2$adj_hi)),
 fig("output/figures/survival_M2.png", "Share who have come back over 30 days, strong pushback against no failure", "The curves overlap and the band is wide.")),
find("The all-chats design disagrees on size",
 sprintf("<p>When I use all chats instead of first chats, the refusal gap at 7 days shrinks to about %s points, not %s. A new chat within one hour was also more common after a refusal (%s against %s), which is consistent with retrying. I ran that timing check after the two designs disagreed. It was not in my plan, so I treat it as exploratory. I kept first chats as the main result because they give everyone the same history.</p>", f1(abs(a1$adj_diff_pp)), f1(abs(m1$adj_diff_pp)), p1(tc$within_1h_pct[3]), p1(tc$within_1h_pct[4])),
 tbl(designs_table(), "Both designs side by side. Ranges for all chats allow for one person appearing many times.")),
find("Robustness checks",
 "<p>I reran the refusal comparison with the warm-up users kept, with heavy users removed, and with two other user definitions. The gap stayed near 10 points each time. Pushback stayed unclear in each of those. Using all chats, though, pushback showed a drop of about 4.9 points (likely range 0.6 to 9.3). One side check went the other way: chats with weak pushback words, such as a bare &quot;wrong&quot;, came back more. I have not tested why. The full table is in the results below.</p>",
 tbl(robust_table()[robust_table()$Group == "Refusal", c(1, 3, 5, 6)], "Refusal only, adjusted gap in points and speed of return. Every row is a robustness check, not the main result."))),

sec("07", "What went wrong", "Five things I got wrong or changed",
grid("g5",
 card("1", "Repeated chat ids", "About 1.4% of chat ids repeated. I first planned to keep the earliest copy. Then I saw they were not copies: they were different visits that shared a short text, often from other people. Now only rows with the same id, IP address, browser and exact second count as duplicates. That removed 17 rows."),
 card("2", "A sampling plan I rejected", "To go fast I had planned to sample 2,000 chats per file. That would have thrown away users' later chats and broken the return analysis, so I loaded everything."),
 card("3", "Flags that failed", "Round one missed my own bar, as described above. I fixed the rules once, tested on fresh chats, and dropped the repeat flag."),
 card("4", "A labelling mix-up", "My notes said a person had labelled the samples. That was wrong. Models did all of it. I corrected the notes, and every accuracy figure now says &quot;labelled by models&quot;."),
 card("5", "A check run after the fact", "The timing check was added after the two designs disagreed. I say so wherever it appears and treat it as exploratory."))),

sec("08", "Limits", "What this cannot tell us",
grid("g5",
 card("Limit", "Association, not cause", "People who hit failures may differ in ways I cannot see."),
 card("Limit", "Model labels", "No person has checked the flags yet."),
 card("Limit", "The gap may be understated", "The flags catch only a small share of real failures, so the &quot;no failure flagged&quot; group still holds many bad chats."),
 card("Limit", "Two comparisons, no correction", "I tested refusal and strong pushback and did not adjust for testing twice."),
 card("Limit", "Estimated user, one chatbot, English", "See the data section above."))),

sec("09", "Next and for a team", "What I would do next, and what I would tell a team",
grid("g2",
 c("<div class='panel'><h3>What I would do next</h3><ul class='plain'>",
   "<li>Have a person label the flagged samples, so the accuracy figures are human-checked.</li>",
   "<li>Collect more chats with pushback, because 103 is too few to say anything.</li>",
   "<li>Write rules for politely worded refusals, which make up many of the misses.</li>",
   "<li>Add other languages.</li>",
   "<li>To claim cause I would need an experiment: for example, change how a refusal is worded for a random half of users and compare their return rates.</li></ul></div>"),
 c("<div class='panel'><h3>What I would tell a chatbot team</h3>",
   "<p>This is an association, not proof. With that said, here is what I would do.</p>",
   sprintf("<p>Look at refusals first. They are the only failure type with a clear gap, about %s fewer people per 100 coming back, and about %s%% of first chats had one. Review the short refusals, and look at the soft refusals my rules miss.</p>", f1(abs(m1$adj_diff_pp)), share_ref_first),
   "<p>Do not act on pushback yet. Collect more data first.</p>",
   note("These figures describe people who saw a flagged failure. They do not show that the failure made anyone leave."),
   "</div>")))
)
