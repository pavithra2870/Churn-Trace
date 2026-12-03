-- Step 3: clean and reshape. Everything is built from raw.wildchat, which is never edited.
-- Rerunning this file rebuilds all tables from scratch.
SET TimeZone = 'UTC';
CREATE SCHEMA IF NOT EXISTS clean;
DROP TABLE IF EXISTS clean.turns;
DROP TABLE IF EXISTS clean.chats;
DROP TABLE IF EXISTS clean.users;
DROP TABLE IF EXISTS clean.users_ip_only;
DROP TABLE IF EXISTS clean.users_ip_ua_lang;
DROP TABLE IF EXISTS clean.cleaning_log;

-- Rule 1: a duplicate = same chat id + IP + user-agent + exact timestamp. Keep one (earliest file first).
-- Every other row is a separate chat, even if the raw chat id repeats.
-- Work on small columns only (rowid points back to the full raw row), so big text is not sorted.
CREATE TEMP TABLE kept AS
SELECT rowid AS raw_rowid, conversation_hash, timestamp, hashed_ip, header."user-agent" AS user_agent,
       language, filename
FROM raw.wildchat
QUALIFY row_number() OVER (
    PARTITION BY conversation_hash, hashed_ip, header."user-agent", timestamp
    ORDER BY filename, rowid) = 1;

-- A new unique chat key, in time order (ties broken the same way every run).
-- The three user-key definitions are kept side by side so the study can be rerun with each.
CREATE TEMP TABLE keyed_users AS
SELECT row_number() OVER (ORDER BY timestamp, conversation_hash, hashed_ip, filename, raw_rowid) AS chat_key,
       *,
       hashed_ip                                                                    AS user_key_ip,
       md5(hashed_ip || '|' || coalesce(user_agent, ''))                            AS user_key_ip_ua,
       md5(hashed_ip || '|' || coalesce(user_agent, '') || '|' || language)         AS user_key_ip_ua_lang
FROM kept;
-- Users: one row per key, with first/last seen, chat count, heavy flag (top 1% by chat count).
-- Main key = IP + user-agent. "warmup" = first seen in the first 4 weeks of the data.
CREATE TABLE clean.users AS
WITH u AS (SELECT user_key_ip_ua AS user_key, min(timestamp) AS first_seen, max(timestamp) AS last_seen, count(*) AS n_chats
           FROM keyed_users GROUP BY 1),
     cut AS (SELECT quantile_disc(n_chats, 0.99) AS p99 FROM u)
SELECT u.*, u.n_chats >= cut.p99 AS is_heavy, u.first_seen < TIMESTAMPTZ '2023-05-07' AS first_seen_in_warmup
FROM u, cut;

CREATE TABLE clean.users_ip_only AS
WITH u AS (SELECT user_key_ip AS user_key, min(timestamp) AS first_seen, max(timestamp) AS last_seen, count(*) AS n_chats
           FROM keyed_users GROUP BY 1),
     cut AS (SELECT quantile_disc(n_chats, 0.99) AS p99 FROM u)
SELECT u.*, u.n_chats >= cut.p99 AS is_heavy, u.first_seen < TIMESTAMPTZ '2023-05-07' AS first_seen_in_warmup
FROM u, cut;

CREATE TABLE clean.users_ip_ua_lang AS
WITH u AS (SELECT user_key_ip_ua_lang AS user_key, min(timestamp) AS first_seen, max(timestamp) AS last_seen, count(*) AS n_chats
           FROM keyed_users GROUP BY 1),
     cut AS (SELECT quantile_disc(n_chats, 0.99) AS p99 FROM u)
SELECT u.*, u.n_chats >= cut.p99 AS is_heavy, u.first_seen < TIMESTAMPTZ '2023-05-07' AS first_seen_in_warmup
FROM u, cut;

-- Chats: one row per conversation.
CREATE TABLE clean.chats AS
SELECT k.chat_key,
       k.conversation_hash AS raw_chat_id,          -- raw id, NOT unique
       k.timestamp         AS chat_ts,
       r.model, r.language, r.country, r.state,
       r.turn              AS turns,
       len(r.conversation) AS n_messages,
       r.redacted, r.toxic,
       k.hashed_ip, k.user_agent,
       k.user_key_ip_ua AS user_key,                -- main key
       k.user_key_ip, k.user_key_ip_ua_lang,
       u.is_heavy AS user_is_heavy,
       k.filename AS source_file
FROM keyed_users k
JOIN raw.wildchat r ON r.rowid = k.raw_rowid
JOIN clean.users u ON u.user_key = k.user_key_ip_ua;
-- Turns: one row per message (text stays inside the local database only).
CREATE TABLE clean.turns AS
SELECT chat_key, i AS msg_index, (i + 1) // 2 AS round_number,
       m.role AS role, m."timestamp" AS msg_ts, m.content AS content, length(m.content) AS n_chars
FROM (SELECT k.chat_key,
             unnest(range(1, len(r.conversation) + 1)) AS i,
             unnest(r.conversation) AS m
      FROM keyed_users k JOIN raw.wildchat r ON r.rowid = k.raw_rowid);
-- Cleaning log: rows removed by each rule.
CREATE TABLE clean.cleaning_log AS
SELECT 1 AS rule_no,
       'Duplicate: same chat id + IP + user-agent + exact time' AS rule,
       (SELECT count(*) FROM raw.wildchat) AS rows_before,
       (SELECT count(*) FROM raw.wildchat) - (SELECT count(*) FROM kept) AS rows_removed,
       (SELECT count(*) FROM kept) AS rows_after
UNION ALL
SELECT 2, 'Info only: kept chats whose raw id is shared with another kept chat (not removed)',
       (SELECT count(*) FROM kept), 0,
       (SELECT coalesce(sum(c), 0) FROM (SELECT count(*) AS c FROM kept GROUP BY conversation_hash HAVING count(*) > 1));


