# Step 8: build the one-page report as plain HTML (no Quarto). Run from the project folder:
#   Rscript r/09_build_report.R      -> writes index.html (project root) and one chart in output/figures
# Reads only totals and rates (no chat text, no user keys). ASCII only on purpose.
source("r/08_report_helpers.R")

png("output/figures/return_rates.png", width = 1100, height = 650, res = 120, bg = "#FAF8F3"); plot_rates(); invisible(dev.off())

m1 <- R("M1"); m2 <- R("M2"); a1 <- R("R8a")
esc <- function(x) gsub(">", "&gt;", gsub("<", "&lt;", gsub("&", "&amp;", x)))
tbl <- function(df, caption = NULL) {
  head <- paste0("<tr>", paste0("<th>", esc(names(df)), "</th>", collapse = ""), "</tr>")
  rows <- apply(df, 1, function(r) paste0("<tr>", paste0("<td>", esc(r), "</td>", collapse = ""), "</tr>"))
  paste0("<div class='tw'><table>", if (!is.null(caption)) paste0("<caption>", caption, "</caption>") else "", head, paste(rows, collapse = ""), "</table></div>")
}
pop_en <- I("main_population_english"); pop_non <- I("main_population_excluded_non_english")
share_ref_first <- sprintf("%.1f", 100 * m1$n_group / as.numeric(pop_en))
share_ref_all <- sprintf("%.1f", 100 * as.numeric(I("english_chats_refusal_flag")) / as.numeric(I("english_chats")))
sql_text <- esc(paste(readLines("sql/06_retention.sql", encoding = "UTF-8"), collapse = "\n"))

css <- "@import url('https://fonts.googleapis.com/css2?family=Besley:wght@500;600&family=IBM+Plex+Sans:wght@400;500;600&family=IBM+Plex+Mono:wght@400;500&display=swap');
:root{--bg:#F4F1EA;--card:#FAF8F3;--line:#DCD6C8;--ink:#1A1917;--muted:#6E6A61;--pine:#1E4D3B;--rust:#C85A32;--ochre:#D49B35;--ox:#9E2A2B;--m:clamp(20px,4.5vw,64px)}
*{box-sizing:border-box}html{scroll-behavior:smooth}
body{font-family:'IBM Plex Sans',Segoe UI,Arial,sans-serif;background:var(--bg);color:var(--ink);margin:0;line-height:1.65;font-size:17px}
h1,h2,h3{font-family:Besley,Georgia,serif;font-weight:600;line-height:1.2}b{font-weight:600}a{color:var(--pine)}
.nav{position:sticky;top:0;z-index:5;background:rgba(250,248,243,.94);border-bottom:1px solid var(--line);backdrop-filter:blur(6px)}
.nav .in{max-width:1480px;margin:0 auto;padding:0 var(--m);height:50px;display:flex;align-items:center;justify-content:space-between}
.brand{font-family:Besley,Georgia,serif;font-weight:600;font-size:1.15em;color:var(--pine);text-decoration:none;display:flex;align-items:center;gap:10px}
.brand i{width:14px;height:14px;background:var(--pine);border-radius:3px;display:inline-block}
.nav a.l{color:var(--ink);text-decoration:none;font-size:.9em;margin-left:22px}.nav a.l:hover{color:var(--pine);text-decoration:underline}
.nav .rows{max-width:1480px;margin:0 auto;padding:0 var(--m) 6px}.nav .row{display:flex;align-items:center;gap:4px;overflow-x:auto;white-space:nowrap;border-top:1px solid var(--line);padding:5px 0;scrollbar-width:thin}
.nav .row a{font-size:.82em;color:var(--ink);text-decoration:none;padding:3px 10px;border-radius:6px}.nav .row a:hover{background:var(--pine);color:var(--card)}.nav .row a:hover em{color:var(--card)}
.nav .row a.group{font-family:'IBM Plex Mono',Consolas,monospace;font-size:.72em;letter-spacing:.08em;text-transform:uppercase;color:var(--pine);min-width:84px;padding-left:0}.nav .row a.group:hover{background:none;text-decoration:underline;color:var(--pine)}
.nav em{font-style:normal;font-family:'IBM Plex Mono',Consolas,monospace;font-size:.85em;color:var(--muted);margin-right:6px}
.wrap{max-width:1480px;margin:0 auto;padding:0 var(--m)}
.hero{padding:84px 0 40px}.eyebrow{font-family:'IBM Plex Mono',Consolas,monospace;font-size:.76em;letter-spacing:.08em;text-transform:uppercase;color:var(--muted);margin:0 0 14px}
.hero h1{font-size:clamp(2.2em,5.4vw,3.7em);margin:0 0 .35em;color:var(--ink);max-width:16em}
.lead{font-size:1.28em;max-width:34em;color:var(--ink);margin:0 0 .6em}.sub{color:var(--muted);max-width:40em;margin:0}
.strip{display:flex;flex-wrap:wrap;gap:14px 48px;align-items:flex-end;margin:36px 0 8px}
.strip>div{padding:0}
.strip .n{font-family:'IBM Plex Mono',Consolas,monospace;font-size:1.35em;white-space:nowrap;font-variant-numeric:tabular-nums;color:var(--pine)}.strip .t{color:var(--muted);font-size:.8em}
.storyhead{padding-top:56px;border-top:1px solid var(--line);margin-top:28px;margin-bottom:12px}.big-h{font-size:clamp(1.7em,3.6vw,2.5em);max-width:20em;margin:.1em 0 .2em}
section.story{padding:44px 0 30px;display:grid;grid-template-columns:260px minmax(0,1fr);column-gap:56px;border-top:1px solid var(--line)}
.sh{position:sticky;top:110px;align-self:start}section.story h2{font-size:1.5em;margin:.1em 0 0}
.sb>*{margin-top:0}.sb>*+*{margin-top:26px}.prose p{max-width:60ch;margin:0 0 .9em}.prose.wide p{max-width:none}
.g2,.g4,.g5,.stats{display:grid;gap:16px}.g2{grid-template-columns:repeat(2,minmax(0,1fr));gap:32px}.g4{grid-template-columns:repeat(4,minmax(0,1fr))}
.g5{grid-template-columns:repeat(6,minmax(0,1fr))}.g5>.card{grid-column:span 2}.g5>.card:nth-child(n+4){grid-column:span 3}
.stack,.stats2{display:grid;gap:14px}
.card,.panel{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:20px 22px}
.card h4{font-family:Besley,Georgia,serif;font-size:1.08em;margin:.25em 0 .5em;line-height:1.25;color:var(--ink)}.card p{margin:0;font-size:.92em;color:#3a3833}
.card .cl{font-family:'IBM Plex Mono',Consolas,monospace;font-size:.7em;letter-spacing:.08em;text-transform:uppercase;color:var(--muted);margin:0}
.panel h3{margin:0 0 .6em;color:var(--pine);font-size:1.15em}.panel p{margin:.6em 0}
.find{display:grid;grid-template-columns:minmax(0,4fr) minmax(0,8fr);gap:40px;align-items:start;padding:30px 0 6px;border-top:1px solid var(--line)}
.find:first-of-type{border-top:0}.ft h3{margin:0 0 .5em;font-size:1.25em;color:var(--pine)}.ft p{margin:0 0 .8em;max-width:46ch}.fm .fig{margin:0}
img{max-width:100%}.fm>img{display:block;width:100%;background:var(--card);border:1px solid var(--line);border-radius:12px;padding:8px}.wideimgs{display:grid;gap:16px}.wideimgs img{width:100%;background:var(--card);border:1px solid var(--line);border-radius:12px;padding:8px}.tw{overflow-x:auto}.g3,.gauto{display:grid;gap:16px;grid-template-columns:repeat(3,minmax(0,1fr))}.gauto{grid-template-columns:repeat(auto-fit,minmax(230px,1fr))}
.results section.story h2{margin:.1em 0 0;border:0;padding:0}.results .sb table{margin:0}.results .sb caption{padding-top:8px}
.hero .eyebrow a{color:var(--pine);text-decoration:underline;text-underline-offset:3px}
.btn{display:inline-block;margin-top:18px;margin-right:12px;padding:9px 16px;border:1px solid var(--pine);border-radius:8px;color:var(--pine);text-decoration:none;font-size:.9em;font-weight:500}.btn:hover{background:var(--pine);color:var(--card)}ul.plain{padding-left:1.1em}ul.plain li{margin:.5em 0}
.choices{margin:1.2em 0}.choices dt{font-weight:600;margin-top:1.1em;color:var(--pine)}.choices dd{margin:.2em 0 0 0}
.fig{margin:0;padding:14px;background:var(--card);border:1px solid var(--line);border-radius:12px}.fig img{margin:0;border:0;width:100%}
.fig figcaption{color:var(--muted);font-size:.85em;margin-top:8px}
.stats{grid-template-columns:repeat(4,minmax(0,1fr))}
.stat{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:18px 20px}
.stat .big{font-family:'IBM Plex Mono',Consolas,monospace;font-size:2em;font-variant-numeric:tabular-nums;color:var(--ink)}.stat.ox .big{color:var(--ox)}.stat.pine .big{color:var(--pine)}.stat .small{color:var(--muted);font-size:.85em}
.note{border:1px solid var(--ochre);background:#FBF4E1;border-radius:8px;padding:12px 16px}.note span{font-family:'IBM Plex Mono',monospace;font-size:.75em;text-transform:uppercase;letter-spacing:.08em;margin-right:8px}
.results{margin-top:56px;padding-top:36px;border-top:1px solid var(--line)}
.results h2{font-size:1.5em;margin:2.2em 0 .5em;border-bottom:1px solid var(--line);padding-bottom:.3em}
.results>p,.results>ul{max-width:900px}.pair{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:24px;align-items:start}.pair img{width:100%;background:var(--card);border:1px solid var(--line);border-radius:12px;padding:8px;margin:0}.pair .tw{margin:0}.results .rh{font-size:clamp(1.7em,3.6vw,2.5em);border:0;margin:.1em 0 .3em}
table{border-collapse:collapse;margin:1.2em 0;font-size:.86em;width:100%;background:var(--card);border:1px solid var(--line)}
th,td{border:1px solid var(--line);padding:7px 10px;text-align:left;font-variant-numeric:tabular-nums}
td{font-family:'IBM Plex Mono',Consolas,monospace;font-size:.92em}td:first-child{font-family:'IBM Plex Sans',sans-serif}
th{background:var(--bg);font-weight:600}caption{caption-side:bottom;text-align:left;color:var(--muted);padding-top:5px;font-size:.92em}
.results>img{display:block;width:100%;background:var(--card);border:1px solid var(--line);border-radius:12px;margin:1em 0;padding:8px}
pre{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:12px;overflow-x:auto;font-family:'IBM Plex Mono',Consolas,monospace;font-size:.78em}
details{margin:1em 0;background:var(--card);border:1px solid var(--line);border-radius:8px;padding:.4em 1em}summary{cursor:pointer;font-weight:600;color:var(--pine)}
.foot{color:var(--muted);font-size:.85em;padding:40px 0 60px}
.tabs{margin-left:auto;display:flex;gap:4px}
.tab{text-decoration:none;color:var(--ink);font-size:.9em;font-weight:500;padding:4px 20px;border-radius:7px}.tab-story{background:var(--pine);color:var(--card)}
.results,.row-results{display:none!important}
body:has(.results:target,.results :target) .results{display:block!important}body:has(.results:target,.results :target) .row-results{display:flex!important}
body:has(.results:target,.results :target) #story,body:has(.results:target,.results :target) .row-story{display:none!important}
body:has(.results:target,.results :target) .tab-story{background:none;color:var(--ink)}body:has(.results:target,.results :target) .tab-results{background:var(--pine);color:var(--card)}
.results{margin-top:0;border-top:0}
.next{border-top:1px solid var(--line);margin-top:36px;padding:48px 0 12px;display:flex;flex-wrap:wrap;gap:20px;align-items:center;justify-content:space-between}
.next p{font-family:Besley,Georgia,serif;font-size:1.4em;margin:0}.go{background:var(--pine);color:var(--card);text-decoration:none;padding:14px 26px;border-radius:10px;font-weight:600}.go:hover{background:var(--ink)}
#story,section.story,#results{scroll-margin-top:110px}
@media(max-width:1100px){.g4{grid-template-columns:repeat(2,minmax(0,1fr))}.stats{grid-template-columns:repeat(2,minmax(0,1fr))}.find{grid-template-columns:1fr}}
@media(max-width:900px){.g3{grid-template-columns:1fr}section.story{grid-template-columns:1fr}.sh{position:static}.g2{grid-template-columns:1fr}.g5{grid-template-columns:1fr}.g5>.card,.g5>.card:nth-child(n+4){grid-column:auto}}
@media(max-width:720px){.strip,.stats{grid-template-columns:1fr}}"

source("r/09_story.R")

html <- c(
"<!doctype html><html lang='en'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>",
"<title>After a bad answer, do people stop coming back?</title><style>", css, "</style></head><body>",
"<nav class='nav'><div class='in'><a class='brand' href='#story'><i></i>ChurnTrace</a><div class='tabs'><a class='tab tab-story' href='#story'>Story</a><a class='tab tab-results' href='#results'>Results</a></div><a class='l' href='https://github.com/pavithra2870/Churn-Trace'>GitHub</a></div><div class='rows'><div class='row row-story'><a href='#s01'><em>1</em>Question</a><a href='#s02'><em>2</em>Data</a><a href='#s03'><em>3</em>Pipeline</a><a href='#s04'><em>4</em>Users and returns</a><a href='#s05'><em>5</em>Failure</a><a href='#s06'><em>6</em>Findings</a><a href='#s07'><em>7</em>What went wrong</a><a href='#s08'><em>8</em>Limits</a><a href='#s09'><em>9</em>Next steps</a></div><div class='row row-results'><a href='#r1'><em>1</em>Answer</a><a href='#r2'><em>2</em>Return rates</a><a href='#r3'><em>3</em>Time to return</a><a href='#r4'><em>4</em>Label accuracy</a><a href='#r5'><em>5</em>Fix first</a><a href='#limits'><em>6</em>Cannot tell</a></div></div></nav>",
"<main class='wrap' id='top'><div id='story'><header class='hero'><p class='eyebrow'>A 7-day retention study &middot; <a href='https://huggingface.co/datasets/allenai/WildChat-1M'>WildChat-1M</a></p>",
"<h1>After a bad answer, do people stop coming back?</h1>",
"<p class='lead'>A chatbot team can see who left. It usually cannot see which answer came right before they went. I tried to find out, using real chats.</p>",
"<p class='sub'>This page tells the story of the project first, then gives the full results.</p>",
"<p style='margin:0'><a class='btn' href='https://github.com/pavithra2870/Churn-Trace'>Code on GitHub</a><a class='btn' href='https://huggingface.co/datasets/allenai/WildChat-1M'>Dataset on Hugging Face</a></p>",
sprintf("<div class='strip'><div><div class='n'>%s</div><div class='t'>chats analysed</div></div><div><div class='n'>%s</div><div class='t'>estimated users (an estimate, not people)</div></div><div><div class='n'>%s to %s</div><div class='t'>period covered</div></div></div></header>", n0(I("chats_after_cleaning")), n0(I("estimated_users_main_key")), I("data_start"), I("data_end")),
story,
"<div class='next'><p>That is the story. The numbers, tables and charts are next.</p><a class='go' href='#results'>Get to the results</a></div></div>",
"<div class='results' id='results'><p class='eyebrow'>The results in full</p><h2 class='rh'>Results</h2>",

"<section class='story' id='r1'><div class='sh'><p class='eyebrow'>Part 1</p><h2>The question and the answer</h2></div><div class='sb'><div class='g2'>",
"<div class='card'><p class='cl'>Question</p><p>When someone's first chat with a chatbot goes badly, are they less likely to start another chat within 7 days?</p></div>",
sprintf("<div class='card'><p class='cl'>Answer</p><p>After a refusal, %s of people came back, against %s when no failure was flagged: a gap of about %s points after adjusting (range %s to %s). For strong pushback the data cannot say, because there are only %s such chats and the range is wide. These are associations, not proof that a failure made anyone leave.</p></div>",
        p1(m1$rate_group), p1(m1$rate_comp), f1(abs(m1$adj_diff_pp)), f1(abs(m1$adj_hi)), f1(abs(m1$adj_lo)), n0(m2$n_group)),

"</div></div></section>",
"<section class='story' id='r2'><div class='sh'><p class='eyebrow'>Part 2</p><h2>The 7-day return rate after each failure type</h2></div><div class='sb'>",
sprintf("<p><b>Who is counted.</b> Each person's first chat only, in English only, with a full 7 days of follow-up, and with people first seen in the opening four weeks of the data removed (a warm-up period, because early users are not truly new). That leaves %s first chats. The %s first chats in other languages are left out of <b>both</b> groups: the failure rules are written in English, so counting them as &quot;no failure&quot; would be wrong. &quot;No failure flagged&quot; means no rule fired; the rules miss most real failures (see part 4).</p>", n0(pop_en), n0(pop_non)),
"<div class='wideimgs'><img src='output/figures/funnel.svg' alt='Funnel from 837,972 chats to the groups compared'><img src='output/figures/timeline.svg' alt='Timeline showing what counts as came back, did not come back, and left out'></div>",
"<div class='find'><div class='ft'><h3>Return rates</h3>",
sprintf("<p>Refusal: a clear gap, about 10 points, and the range stays well below zero. Strong pushback: no clear gap either way. The range runs from %s to %s points, so it fits no effect and it fits a sizeable drop. A null result here means &quot;not enough data&quot;, not &quot;no effect&quot;. The Repeat rule was dropped after the first hand check, so it has no row.</p>", f1(m2$adj_lo), pts(m2$adj_hi)),
"</div><div class='fm'>",
"<img src='output/figures/return_rates.png' alt='Refusal: 27 percent came back within 7 days against 39 percent with no failure flagged. Strong pushback: 36 percent against 37 percent, wide range because only 103 chats.'>",
"</div></div>",
"<div class='pair'>", tbl(rates_table()),
tbl(gaps_table(), "Gaps are in percentage points. 'After adjusting' accounts for the chatbot model, the number of turns and the start week."), "</div>",
"<div class='find'><div class='ft'><h3>Both designs</h3>",
"<p><b>The same question using all chats, shown beside the main result.</b> The main result uses first chats only, because everyone then has the same history (none). The all-chats design includes every chat and adjusts for how many chats the person already had.</p>",
sprintf("<p>Both designs show a lower 7-day return rate after a refusal, but not by the same amount: about %s points lower in first chats, about %s points lower in all chats. Part 3 explains why. The first-chat design is the main result.</p>", f1(abs(m1$adj_diff_pp)), f1(abs(a1$adj_diff_pp))),
"</div><div class='fm'>",
tbl(designs_table(), "Ranges for all chats allow for one person appearing many times, which is why they are wide."),
"</div></div>",
"<details><summary>Robustness checks (not the main result): show table</summary>",
tbl(robust_table(), "Each row repeats the main comparison with one change. Gaps are in percentage points. Every result is shown, including the null ones."),
"<p>Weak pushback (words like &quot;wrong&quot; on their own) goes the other way: those chats come back more. The reason is untested. The weak-pushback and any-length refusal rows use side-check flags that were never meant for the main result.</p></details>",
paste0("<details><summary>How &quot;came back&quot; is computed (SQL): show code</summary><pre>", sql_text, "</pre></details>"),

"</div></section>",
"<section class='story' id='r3'><div class='sh'><p class='eyebrow'>Part 3</p><h2>Time until the next chat</h2></div><div class='sb'>",
"<p>Both charts show the share who have come back, with 95% bands, for the same chats as the main result.</p>",
"<div class='pair'><img src='output/figures/survival_M1.png' alt='Share who have come back over 30 days. The refusal curve stays below the no-failure curve from day 1.'><img src='output/figures/survival_M2.png' alt='Strong pushback and no-failure curves overlap; the pushback band is wide.'></div>",
tbl(surv_table(), "Share who have come back by each day, with 95% range in brackets."),
"<div class='g2'>",
sprintf("<div class='card'><p>After adjusting, the speed of coming back after a refusal (first chats) is lower: hazard ratio %s (range %s); a value below 1 means slower. For strong pushback it is %s (range %s), which includes 1, meaning no clear difference.</p></div>",
        f2(m1$hazard_ratio), rg(m1$hr_lo, m1$hr_hi, f2), f2(m2$hazard_ratio), rg(m2$hr_lo, m2$hr_hi, f2)),
sprintf("<div class='card'><p><b>Why all chats show a small drop at 7 days but a hazard ratio above 1.</b> The two numbers ask different questions. The 7-day figure asks: had a new chat started by day 7? The hazard ratio asks: how fast does the next chat come, over the whole follow-up? In the all-chats design, a new chat within one hour is more common after a refusal (%s against %s), which is consistent with retrying the same request. That pushes the speed measure up. By day 7 the order flips (%s against %s), so slightly fewer people have come back at all. Quick restarts and fewer returns can sit side by side. In first chats there is no such pattern: new chats are rarer after a refusal at every point.</p></div>",
        p1(tc$within_1h_pct[3]), p1(tc$within_1h_pct[4]), p1(tc$within_7d_pct[3]), p1(tc$within_7d_pct[4])),
"</div>",
tbl(timing_table(), "EXPLORATORY. This check was added after the two designs disagreed and was not in the written plan. It describes timing only; it does not show why people restarted."),

"</div></section>",
"<section class='story' id='r4'><div class='sh'><p class='eyebrow'>Part 4</p><h2>How accurate the failure labels are</h2></div><div class='sb'><div class='find'><div class='ft'>",
"<p>Each flag is a plain rule on wording, not a model. To test them, about 25 chats per flag were sampled from the chats the flag marked, plus 100 chats it did not mark. <b>All labels so far were made by models, not by a person</b>, so the figures below are &quot;labelled by models&quot; and have not been human-checked.</p>",
sprintf("<p>The flags are fairly accurate when they fire but find only a small share of real failures. In the sample of chats with no flag (labelled by models), about 1 in 50 one-turn chats and about 1 in 5 longer chats still held a real failure, many of them politely worded refusals or complaints with no keyword. Putting that together, the two flags catch roughly %.0f in 100 real failures (range %.0f to %.0f; a rough estimate from small samples). So the &quot;no failure flagged&quot; group still contains many bad chats, and <b>the gaps shown here may understate the true gap</b>. The pushback accuracy rests on 25 chats, so its range is wide too.</p>",
        hc$catch_pct[1], hc$catch_lo[1], hc$catch_hi[1]),
"</div><div class='fm'>",
tbl(handcheck_table(), "How often a flag is right when it fires (labelled by models)."),
"</div></div></div></section>",

"<section class='story' id='r5'><div class='sh'><p class='eyebrow'>Part 5</p><h2>What to fix first</h2></div><div class='sb'><div class='g3'>",
sprintf("<div class='card'><p><b>Refusals.</b> They are the only failure type with a clear gap: about %s fewer people per 100 came back within 7 days. They are also the most common flagged failure: of %s English chats with any flag, %s were refusals, about %s%% of all %s English chats. Among first chats, %s of %s (about %s%%) had one. In count terms the gap is about %s returns among those %s chats; that is the size of the gap, not proof of what caused it.</p></div>",
        f1(abs(m1$adj_diff_pp)), n0(I("english_chats_any_flag")), n0(I("english_chats_refusal_flag")), share_ref_all, n0(I("english_chats")),
        n0(m1$n_group), n0(pop_en), share_ref_first, n0(round(m1$n_group * abs(m1$adj_diff_pp) / 100)), n0(m1$n_group)),
sprintf("<div class='card'><p><b>Pushback</b> cannot be ranked yet: %s chats is too few. Collecting more chats would be the first thing to do before acting on it.</p></div>", n0(m2$n_group)),
"<div class='card'><p><b>First step.</b> A sensible first step, on association alone, is to review short refusals, since they show the clearest gap, and to look at the soft refusals the rules miss.</p></div></div></div></section>",

"<section class='story' id='limits'><div class='sh'><p class='eyebrow'>Part 6</p><h2>What the data cannot tell us</h2></div><div class='sb'><div class='gauto'>",
"<div class='card'><p><b>Cause.</b> It cannot show that a failure made someone leave. People who hit failures may differ in ways we cannot see.</p></div>",
"<div class='card'><p><b>People.</b> A &quot;user&quot; is an estimate built from a scrambled IP address plus browser details. One key can be several people, and one person can have several keys. Results were rerun with two other definitions of a user and the picture held.</p></div>",
"<div class='card'><p><b>Failures.</b> The flags are rules. They are fairly accurate when they fire but miss most real failures, and their accuracy was labelled by models, not by a person.</p></div>",
sprintf("<div class='card'><p><b>Languages.</b> Only English is analysed, because the rules are written in English. %s first chats in other languages are excluded, not counted as &quot;no failure&quot;.</p></div>", n0(pop_non)),
sprintf("<div class='card'><p><b>Who is in the data.</b> One free chatbot, one period (%s to %s), people who chose to use it. It is not all AI users, and the data may not start at the chatbot's launch.</p></div>", I("data_start"), I("data_end")),
"<div class='card'><p><b>Time.</b> People near the end of the data have less time to return, so chats without a full 7 days of follow-up are left out.</p></div>",
sprintf("<div class='card'><p><b>Small groups.</b> Strong pushback has only %s first chats, so its range is wide.</p></div>", n0(m2$n_group)),
"</div></div></section>",
"</div><p class='foot'>Associations only, not causes. Flag accuracy was labelled by models. Data: <a href='https://huggingface.co/datasets/allenai/WildChat-1M'>WildChat-1M</a> (ODC-BY). Code: <a href='https://github.com/pavithra2870/Churn-Trace'>GitHub</a>.</p></main><script>function go(){var e=document.getElementById(location.hash.slice(1));if(e)setTimeout(function(){e.scrollIntoView({behavior:'instant'})},60)}addEventListener('hashchange',go);addEventListener('load',function(){go();document.fonts.ready.then(go);setTimeout(go,400)})</script></body></html>")

writeLines(html, "index.html", useBytes = TRUE)
cat("Wrote index.html\n")
