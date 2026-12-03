"""Step 1: save a small sample of WildChat-1M (about 2000 rows) to data/sample."""
import pyarrow.parquet as pq
from huggingface_hub import HfFileSystem

FILE = "datasets/allenai/WildChat-1M/data/train-00000-of-00014.parquet"
fs = HfFileSystem()
with fs.open(FILE, "rb") as f:
    pf = pq.ParquetFile(f)
    print("row groups:", pf.num_row_groups, "| total rows in this file:", pf.metadata.num_rows)
    table = pf.read_row_group(0)
print("rows read:", table.num_rows)
table = table.slice(0, 2000)
pq.write_table(table, "data/sample/wildchat_sample.parquet")
print("saved", table.num_rows, "rows")
