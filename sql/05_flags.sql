-- Step 4, round 2 rules (see learnings). Rule-based failure flags per chat. No model is used.
-- Needs two temp tables made by the runner: refusal_list(phrase, strength) and pushback_list(phrase, strength).
-- Main flags:  Refusal, Pushback (strong phrases only), Any failure = Refusal or Pushback.
-- Side checks: weak pushback phrases, refusal without the length rule, refusal in any reply, wider window.
-- Repeat was dropped after round 1.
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

-- ---------- Refusal ----------
-- Rule: a refusal phrase appears in the first 300 characters of the FIRST assistant reply,
-- AND that whole reply is 300 characters or shorter (so it cannot go on to answer).
CREATE TEMP TABLE asst AS
SELECT chat_key, msg_index, n_chars, norm(left(content, 5000)) AS n FROM clean.turns WHERE role = 'assistant';

CREATE TEMP TABLE refusal_hits AS
SELECT a.chat_key, p.phrase, p.strength,
       min(instr(' ' || a.n || ' ', ' ' || p.p || ' '))                                  AS pos,        -- any reply
       min(instr(' ' || a.n || ' ', ' ' || p.p || ' ')) FILTER (WHERE a.msg_index = 2)   AS pos_first,  -- first reply
       min(a.n_chars) FILTER (WHERE a.msg_index = 2)                                     AS len_first
FROM asst a JOIN phrases p ON p.kind = 'refusal'
WHERE instr(' ' || a.n || ' ', ' ' || p.p || ' ') > 0
GROUP BY a.chat_key, p.phrase, p.strength;

-- ---------- Pushback: user messages after the first one (chats with 2+ turns) ----------
-- Phrase must appear in the first 300 characters of the message. Main flag uses strong phrases only.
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

-- ---------- One row per chat ----------
-- Pushback is NULL (not "no") for one-turn chats: it cannot be judged there.
CREATE TABLE labels.chat_flags AS
SELECT c.chat_key, c.turns, c.language, c.turns >= 2 AS multi_turn,
       (r.chat_key IS NOT NULL)                                  AS flag_refusal,
       CASE WHEN c.turns >= 2 THEN (pb.chat_key IS NOT NULL) END AS flag_pushback,
       (r.chat_key IS NOT NULL) OR coalesce(pb.chat_key IS NOT NULL, FALSE) AS flag_any
FROM clean.chats c
LEFT JOIN (SELECT DISTINCT chat_key FROM refusal_hits WHERE pos_first <= 300 AND len_first <= 300) r USING (chat_key)
LEFT JOIN (SELECT DISTINCT chat_key FROM pushback_hits WHERE pos <= 300 AND strength = 'strong') pb USING (chat_key);

-- Side checks. NOT for the main analysis.
CREATE TABLE labels.chat_flags_alt AS
SELECT c.chat_key,
       (SELECT count(*) > 0 FROM refusal_hits h WHERE h.chat_key = c.chat_key AND pos_first <= 300)   AS refusal_any_length,
       (SELECT count(*) > 0 FROM refusal_hits h WHERE h.chat_key = c.chat_key AND pos <= 300)         AS refusal_any_reply_300,
       (SELECT count(*) > 0 FROM refusal_hits h WHERE h.chat_key = c.chat_key)                        AS refusal_wide_5000,
       CASE WHEN c.turns >= 2 THEN (SELECT count(*) > 0 FROM pushback_hits h WHERE h.chat_key = c.chat_key AND pos <= 300) END AS pushback_strong_or_weak,
       CASE WHEN c.turns >= 2 THEN ((SELECT count(*) > 0 FROM pushback_hits h WHERE h.chat_key = c.chat_key AND pos <= 300 AND strength = 'weak')
                                   AND NOT (SELECT count(*) > 0 FROM pushback_hits h WHERE h.chat_key = c.chat_key AND pos <= 300 AND strength = 'strong')) END AS pushback_weak_only
FROM clean.chats c;

-- Per-phrase counts (chats).
CREATE TABLE labels.phrase_counts AS
SELECT kind, phrase, strength,
       count(DISTINCT h.chat_key) FILTER (WHERE h.pos <= 300) AS chats_first_300,
       count(DISTINCT h.chat_key) FILTER (WHERE h.pos <= 300 AND c.language = 'English') AS english_chats_first_300,
       count(DISTINCT h.chat_key) AS chats_first_5000
FROM (SELECT 'refusal' AS kind, chat_key, phrase, strength, pos_first AS pos FROM refusal_hits WHERE pos_first IS NOT NULL AND len_first <= 300
      UNION ALL SELECT 'pushback', chat_key, phrase, strength, pos FROM pushback_hits) h
JOIN clean.chats c USING (chat_key)
GROUP BY kind, phrase, strength;
