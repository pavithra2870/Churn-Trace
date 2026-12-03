-- Step 6: retention tables. This file is a template: the runner fills in the user-key definition
-- (@SUFFIX@ @KEYCOL@ @USERS@) and runs it once per definition (main = IP + user-agent, IP only, IP + user-agent + language).
--
-- Definitions (fixed by the student before any return rate was built):
--   A chat STARTS at its first message and ENDS at its last message. (The raw chat time is the LAST message.)
--   "Came back" = the same user key starts a NEW chat strictly after this chat's end, within 7 days.
--   A chat starting in the same second as the end does not count.
--   A chat needs 7 full days of follow-up (end + 7 days <= end of the data), otherwise returned_7d is NULL (left out).
--   Warm-up = users first seen in the first 28 days of the data. They are flagged, never removed.
SET TimeZone = 'UTC';
CREATE SCHEMA IF NOT EXISTS retention;

-- Data window and chat start/end times (shared by all three user-key definitions).
CREATE TABLE IF NOT EXISTS retention.chat_times AS
SELECT chat_key, min(msg_ts) AS start_ts, max(msg_ts) AS end_ts FROM clean.turns GROUP BY chat_key;

CREATE TABLE IF NOT EXISTS retention.bounds AS
SELECT min(start_ts) AS data_start, max(end_ts) AS data_end,
       min(start_ts) + INTERVAL 28 DAY AS warmup_end, 7 AS followup_days
FROM retention.chat_times;

DROP TABLE IF EXISTS retention.chat_returns@SUFFIX@;
CREATE TABLE retention.chat_returns@SUFFIX@ AS
WITH base AS (
  SELECT c.chat_key, c.@KEYCOL@ AS user_key, t.start_ts, t.end_ts,
         c.language, c.model, c.turns, u.is_heavy AS user_is_heavy,
         f.flag_refusal, f.flag_pushback, f.flag_any
  FROM clean.chats c
  JOIN retention.chat_times t USING (chat_key)
  JOIN @USERS@ u ON u.user_key = c.@KEYCOL@
  JOIN labels.chat_flags f USING (chat_key)
),
ordered AS (
  SELECT *,
         row_number() OVER (PARTITION BY user_key ORDER BY start_ts, chat_key) - 1 AS prior_chats,
         min(start_ts) OVER (PARTITION BY user_key) AS user_first_start
  FROM base
),
nxt AS (   -- the earliest chat of the same user that starts strictly after this chat ends
  SELECT a.chat_key, b.start_ts AS next_start_ts
  FROM base a ASOF LEFT JOIN base b ON a.user_key = b.user_key AND a.end_ts < b.start_ts
)
SELECT o.chat_key, o.user_key, o.start_ts, o.end_ts,
       date_trunc('week', o.start_ts)::DATE                             AS week_start,
       o.language, o.model, o.turns, o.user_is_heavy,
       o.flag_refusal, o.flag_pushback, o.flag_any,
       o.prior_chats, (o.prior_chats = 0)                               AS is_first_chat,
       o.user_first_start, (o.user_first_start < b.warmup_end)          AS user_first_in_warmup,
       n.next_start_ts,
       (epoch(n.next_start_ts) - epoch(o.end_ts)) / 3600.0              AS hours_to_return,
       (n.next_start_ts IS NOT NULL)                                    AS returned_any,
       (o.end_ts + INTERVAL 7 DAY <= b.data_end)                        AS has_followup,
       CASE WHEN o.end_ts + INTERVAL 7 DAY <= b.data_end
            THEN (n.next_start_ts IS NOT NULL AND n.next_start_ts <= o.end_ts + INTERVAL 7 DAY) END AS returned_7d,
       -- for survival curves: days until the return, or days watched without one (censored)
       COALESCE(epoch(n.next_start_ts), epoch(b.data_end)) / 86400.0 - epoch(o.end_ts) / 86400.0 AS days_observed
FROM ordered o JOIN nxt n USING (chat_key) CROSS JOIN retention.bounds b;
