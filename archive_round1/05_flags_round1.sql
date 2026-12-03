-- Step 4 (DRAFT rules, not approved yet): rule-based failure flags per chat.
-- Needs two temp tables made by the runner: refusal_list(phrase, strength) and pushback_list(phrase, strength).
-- Everything looks inside the same chat only. No model is used.
SET TimeZone = 'UTC';
CREATE SCHEMA IF NOT EXISTS labels;
DROP TABLE IF EXISTS labels.chat_flags;
DROP TABLE IF EXISTS labels.chat_flags_alt;
DROP TABLE IF EXISTS labels.phrase_counts;

-- Same cleaning for every text we compare: lower case, apostrophes removed, other punctuation -> space, spaces squeezed.
CREATE OR REPLACE TEMP MACRO norm(x) AS
  trim(regexp_replace(regexp_replace(lower(replace(replace(x, '’', ''), '''', '')),
                                     '[^\p{L}\p{N}\s]', ' ', 'g'), '\s+', ' ', 'g'));

CREATE TEMP TABLE phrases AS
SELECT 'refusal' AS kind, phrase, strength, norm(phrase) AS p FROM refusal_list
UNION ALL
SELECT 'pushback', phrase, strength, norm(phrase) FROM pushback_list;

-- ---------- Refusal: assistant replies ----------
-- Rule: phrase must appear in the first 300 characters of the FIRST assistant reply.
-- Side checks (counts only): any assistant reply, and a wider window (first 5000 characters).
CREATE TEMP TABLE asst AS
SELECT chat_key, msg_index, norm(left(content, 5000)) AS n FROM clean.turns WHERE role = 'assistant';

CREATE TEMP TABLE refusal_hits AS
SELECT a.chat_key, p.phrase, p.strength,
       min(instr(' ' || a.n || ' ', ' ' || p.p || ' ')) AS pos,                                   -- any reply
       min(instr(' ' || a.n || ' ', ' ' || p.p || ' ')) FILTER (WHERE a.msg_index = 2) AS pos_first  -- first reply
FROM asst a JOIN phrases p ON p.kind = 'refusal'
WHERE instr(' ' || a.n || ' ', ' ' || p.p || ' ') > 0
GROUP BY a.chat_key, p.phrase, p.strength;

-- ---------- Pushback: user messages after the first one ----------
-- Draft window: phrase must appear in the first 300 characters of the message.
CREATE TEMP TABLE users_later AS
SELECT t.chat_key, norm(left(t.content, 5000)) AS n
FROM clean.turns t JOIN clean.chats c USING (chat_key)
WHERE t.role = 'user' AND t.msg_index >= 3 AND c.turns >= 2;

CREATE TEMP TABLE pushback_hits AS
SELECT u.chat_key, p.phrase, p.strength,
       min(instr(' ' || u.n || ' ', ' ' || p.p || ' ')) AS pos
FROM users_later u JOIN phrases p ON p.kind = 'pushback'
WHERE instr(' ' || u.n || ' ', ' ' || p.p || ' ') > 0
GROUP BY u.chat_key, p.phrase, p.strength;

-- ---------- Repeat: a user message equals the user message before it ----------
-- Draft rule: same text after removing case and punctuation (exact).
-- Looser version (counts only): word overlap of 80% or more, both messages 4+ words.
CREATE TEMP TABLE umsg AS
SELECT chat_key, msg_index, md5(n) AS h, length(n) AS len,
       list_distinct(string_split(left(n, 2000), ' ')) AS words
FROM (SELECT t.chat_key, t.msg_index, norm(t.content) AS n
      FROM clean.turns t JOIN clean.chats c USING (chat_key)
      WHERE t.role = 'user' AND c.turns >= 2);

CREATE TEMP TABLE pairs AS
SELECT chat_key, msg_index, len, h, words,
       lag(h) OVER w AS prev_h, lag(words) OVER w AS prev_words
FROM umsg WINDOW w AS (PARTITION BY chat_key ORDER BY msg_index);

CREATE TEMP TABLE repeat_pairs AS
SELECT chat_key,
       (prev_h IS NOT NULL AND h = prev_h AND len > 0) AS is_exact,
       (prev_h IS NOT NULL AND h <> prev_h AND len(words) >= 4 AND len(prev_words) >= 4
        AND len(list_intersect(words, prev_words)) * 1.0
            / (len(words) + len(prev_words) - len(list_intersect(words, prev_words))) >= 0.8) AS is_loose
FROM pairs;

-- ---------- One row per chat ----------
-- Repeat and Pushback are NULL (not "no") for one-turn chats: they cannot be judged there.
CREATE TABLE labels.chat_flags AS
SELECT c.chat_key, c.turns, c.language, c.turns >= 2 AS multi_turn,
       (r.chat_key IS NOT NULL)                                       AS flag_refusal,
       CASE WHEN c.turns >= 2 THEN (rp.chat_key IS NOT NULL) END      AS flag_repeat,
       CASE WHEN c.turns >= 2 THEN (pb.chat_key IS NOT NULL) END      AS flag_pushback,
       (r.chat_key IS NOT NULL) OR coalesce(rp.chat_key IS NOT NULL, FALSE) OR coalesce(pb.chat_key IS NOT NULL, FALSE) AS flag_any
FROM clean.chats c
LEFT JOIN (SELECT DISTINCT chat_key FROM refusal_hits WHERE pos_first <= 300) r USING (chat_key)
LEFT JOIN (SELECT DISTINCT chat_key FROM repeat_pairs WHERE is_exact) rp USING (chat_key)
LEFT JOIN (SELECT DISTINCT chat_key FROM pushback_hits WHERE pos <= 300) pb USING (chat_key);

-- Alternatives for comparison only. NOT for analysis.
CREATE TABLE labels.chat_flags_alt AS
SELECT c.chat_key,
       (SELECT count(*) > 0 FROM refusal_hits h WHERE h.chat_key = c.chat_key AND pos <= 300)                  AS refusal_any_reply_300,
       (SELECT count(*) > 0 FROM refusal_hits h WHERE h.chat_key = c.chat_key)                                 AS refusal_wide_5000,
       (SELECT count(*) > 0 FROM refusal_hits h WHERE h.chat_key = c.chat_key AND pos_first <= 300 AND strength = 'strong') AS refusal_strong_only,
       CASE WHEN c.turns >= 2 THEN (SELECT count(*) > 0 FROM pushback_hits h WHERE h.chat_key = c.chat_key) END AS pushback_wide_5000,
       CASE WHEN c.turns >= 2 THEN (SELECT count(*) > 0 FROM pushback_hits h WHERE h.chat_key = c.chat_key AND pos <= 300 AND strength = 'strong') END AS pushback_strong_only,
       CASE WHEN c.turns >= 2 THEN (SELECT count(*) > 0 FROM repeat_pairs h WHERE h.chat_key = c.chat_key AND (is_exact OR is_loose)) END AS repeat_loose_incl_exact
FROM clean.chats c;

-- Per-phrase counts (chats), so each phrase can be kept or dropped.
CREATE TABLE labels.phrase_counts AS
SELECT kind, phrase, strength,
       count(DISTINCT h.chat_key) FILTER (WHERE h.pos <= 300) AS chats_first_300,
       count(DISTINCT h.chat_key) FILTER (WHERE h.pos <= 300 AND c.language = 'English') AS english_chats_first_300,
       count(DISTINCT h.chat_key) AS chats_first_5000
FROM (SELECT 'refusal' AS kind, chat_key, phrase, strength, pos_first AS pos FROM refusal_hits WHERE pos_first IS NOT NULL
      UNION ALL SELECT 'pushback', chat_key, phrase, strength, pos FROM pushback_hits) h
JOIN clean.chats c USING (chat_key)
GROUP BY kind, phrase, strength;
