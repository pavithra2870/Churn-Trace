"""Download all 14 WildChat-1M files into data/raw (skips files already there)."""
from huggingface_hub import snapshot_download
snapshot_download(repo_id="allenai/WildChat-1M", repo_type="dataset",
                  allow_patterns=["data/*.parquet", "LICENSE.md"],
                  local_dir="data/raw")
print("done")
