-- Checks on the raw table. Each row: check name, how many rows break it.
-- The pipeline stops if any "bad_rows" is above 0.
SET TimeZone = 'UTC';
SELECT 'row count matches the source files' AS check_name,
       abs((SELECT count(*) FROM raw.wildchat) -
           (SELECT count(*) FROM read_parquet('data/raw/data/*.parquet'))) AS bad_rows
UNION ALL SELECT 'no missing chat id',      count(*) FROM raw.wildchat WHERE conversation_hash IS NULL OR conversation_hash = ''
UNION ALL SELECT 'no missing time',         count(*) FROM raw.wildchat WHERE timestamp IS NULL
UNION ALL SELECT 'time inside 2023-04-09 to 2024-04-30', count(*) FROM raw.wildchat
          WHERE timestamp < TIMESTAMPTZ '2023-04-09' OR timestamp >= TIMESTAMPTZ '2024-04-30'
UNION ALL SELECT 'no missing scrambled IP', count(*) FROM raw.wildchat WHERE hashed_ip IS NULL OR hashed_ip = ''
UNION ALL SELECT 'no missing browser details', count(*) FROM raw.wildchat WHERE header IS NULL
UNION ALL SELECT 'no missing language',     count(*) FROM raw.wildchat WHERE language IS NULL
UNION ALL SELECT 'every chat has messages', count(*) FROM raw.wildchat WHERE conversation IS NULL OR len(conversation) = 0
UNION ALL SELECT 'only user and assistant roles', count(*) FROM
          (SELECT unnest(conversation).role AS r FROM raw.wildchat) WHERE r NOT IN ('user','assistant');
