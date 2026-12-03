-- Checks on the retention tables (template, run once per user-key definition). Each row: check name, bad rows.
-- The pipeline stops if any "bad_rows" is above 0.
SET TimeZone = 'UTC';
SELECT 'one row per chat' AS check_name,
       abs((SELECT count(*) FROM retention.chat_returns@SUFFIX@) - (SELECT count(*) FROM clean.chats))
     + ((SELECT count(*) FROM retention.chat_returns@SUFFIX@) - (SELECT count(DISTINCT chat_key) FROM retention.chat_returns@SUFFIX@)) AS bad_rows
UNION ALL SELECT 'every chat ends at or after it starts',
       (SELECT count(*) FROM retention.chat_returns@SUFFIX@ WHERE end_ts < start_ts)
UNION ALL SELECT 'a return starts strictly after the chat ends',
       (SELECT count(*) FROM retention.chat_returns@SUFFIX@ WHERE next_start_ts IS NOT NULL AND next_start_ts <= end_ts)
UNION ALL SELECT 'time to return is above zero',
       (SELECT count(*) FROM retention.chat_returns@SUFFIX@ WHERE hours_to_return IS NOT NULL AND hours_to_return <= 0)
UNION ALL SELECT 'follow-up flag matches the 7-day rule',
       (SELECT count(*) FROM retention.chat_returns@SUFFIX@ r, retention.bounds b WHERE r.has_followup <> (r.end_ts + INTERVAL 7 DAY <= b.data_end))
UNION ALL SELECT 'returned_7d is missing only when there is no follow-up',
       (SELECT count(*) FROM retention.chat_returns@SUFFIX@ WHERE (returned_7d IS NULL) = has_followup)
UNION ALL SELECT 'returned_7d agrees with time to return',
       (SELECT count(*) FROM retention.chat_returns@SUFFIX@ WHERE has_followup AND returned_7d <> (hours_to_return IS NOT NULL AND hours_to_return <= 168))
UNION ALL SELECT 'exactly one first chat per user',
       abs((SELECT count(*) FROM retention.chat_returns@SUFFIX@ WHERE is_first_chat) - (SELECT count(DISTINCT user_key) FROM retention.chat_returns@SUFFIX@))
UNION ALL SELECT 'no user first seen after one of its chats',
       (SELECT count(*) FROM retention.chat_returns@SUFFIX@ WHERE user_first_start > start_ts)
UNION ALL SELECT 'first chat is the earliest start of the user',
       (SELECT count(*) FROM retention.chat_returns@SUFFIX@ WHERE is_first_chat AND start_ts <> user_first_start)
UNION ALL SELECT 'time inside the data window',
       (SELECT count(*) FROM retention.chat_returns@SUFFIX@ r, retention.bounds b WHERE r.start_ts < b.data_start OR r.end_ts > b.data_end)
UNION ALL SELECT 'flags carried over unchanged',
       (SELECT count(*) FROM retention.chat_returns@SUFFIX@ r JOIN labels.chat_flags f USING (chat_key)
         WHERE r.flag_refusal IS DISTINCT FROM f.flag_refusal OR r.flag_pushback IS DISTINCT FROM f.flag_pushback OR r.flag_any IS DISTINCT FROM f.flag_any);
