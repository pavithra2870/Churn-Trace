-- Checks on the cleaned tables. Each row: check name, how many rows break it.
-- The pipeline stops if any "bad_rows" is above 0.
SET TimeZone = 'UTC';
SELECT 'chats: one row per chat key' AS check_name,
       (SELECT count(*) - count(DISTINCT chat_key) FROM clean.chats) AS bad_rows
UNION ALL SELECT 'chats: no leftover duplicates (id + IP + browser + time)',
       (SELECT count(*) - count(DISTINCT (raw_chat_id, hashed_ip, user_agent, chat_ts)) FROM clean.chats)
UNION ALL SELECT 'chats: raw rows minus removed rows = chats',
       abs((SELECT count(*) FROM raw.wildchat) - (SELECT sum(rows_removed) FROM clean.cleaning_log) - (SELECT count(*) FROM clean.chats))
UNION ALL SELECT 'chats: no missing key, time, user key',
       (SELECT count(*) FROM clean.chats WHERE chat_key IS NULL OR chat_ts IS NULL OR user_key IS NULL OR user_key_ip IS NULL OR user_key_ip_ua_lang IS NULL)
UNION ALL SELECT 'chats: time inside 2023-04-09 to 2024-04-30',
       (SELECT count(*) FROM clean.chats WHERE chat_ts < TIMESTAMPTZ '2023-04-09' OR chat_ts >= TIMESTAMPTZ '2024-04-30')
UNION ALL SELECT 'chats: turns count matches messages (2 per turn)',
       (SELECT count(*) FROM clean.chats WHERE n_messages <> 2 * turns)
UNION ALL SELECT 'turns: message count matches chats',
       abs((SELECT count(*) FROM clean.turns) - (SELECT sum(n_messages) FROM clean.chats))
UNION ALL SELECT 'turns: every turn belongs to a chat',
       (SELECT count(*) FROM clean.turns t WHERE NOT EXISTS (SELECT 1 FROM clean.chats c WHERE c.chat_key = t.chat_key))
UNION ALL SELECT 'turns: every chat starts with a user message',
       (SELECT count(*) FROM clean.turns WHERE msg_index = 1 AND role <> 'user')
UNION ALL SELECT 'turns: roles alternate user, assistant',
       (SELECT count(*) FROM clean.turns WHERE role <> CASE WHEN msg_index % 2 = 1 THEN 'user' ELSE 'assistant' END)
UNION ALL SELECT 'users: one row per user key (main)',
       (SELECT count(*) - count(DISTINCT user_key) FROM clean.users)
UNION ALL SELECT 'users: chat counts add up to all chats (main)',
       abs((SELECT sum(n_chats) FROM clean.users) - (SELECT count(*) FROM clean.chats))
UNION ALL SELECT 'users: no user first seen after one of its chats (main)',
       (SELECT count(*) FROM clean.chats c JOIN clean.users u USING (user_key) WHERE u.first_seen > c.chat_ts OR u.last_seen < c.chat_ts)
UNION ALL SELECT 'users: no user first seen after one of its chats (IP only)',
       (SELECT count(*) FROM clean.chats c JOIN clean.users_ip_only u ON u.user_key = c.user_key_ip WHERE u.first_seen > c.chat_ts OR u.last_seen < c.chat_ts)
UNION ALL SELECT 'users: no user first seen after one of its chats (IP + browser + language)',
       (SELECT count(*) FROM clean.chats c JOIN clean.users_ip_ua_lang u ON u.user_key = c.user_key_ip_ua_lang WHERE u.first_seen > c.chat_ts OR u.last_seen < c.chat_ts)
UNION ALL SELECT 'users: chat counts add up (IP only and IP + browser + language)',
       abs((SELECT sum(n_chats) FROM clean.users_ip_only) - (SELECT count(*) FROM clean.chats))
       + abs((SELECT sum(n_chats) FROM clean.users_ip_ua_lang) - (SELECT count(*) FROM clean.chats));
