-- Step 2: load the raw data into DuckDB, untouched.
-- Nobody edits this table. Every later table is built from it.
SET TimeZone = 'UTC';
CREATE SCHEMA IF NOT EXISTS raw;
DROP TABLE IF EXISTS raw.wildchat;
CREATE TABLE raw.wildchat AS
SELECT * FROM read_parquet('data/raw/data/*.parquet', filename = true);
-- (the only extra column is "filename": which file each row came from)
