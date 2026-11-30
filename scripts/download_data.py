"""
Step 1. Download the two Parquet files of fancyzhx/dbpedia_14 from Hugging Face.

The repository revision is pinned in common.py, so every run gets the same bytes.
Files already downloaded are not downloaded again.

    uv run scripts/download_data.py
"""

from huggingface_hub import hf_hub_download

from common import DATASET, DATASET_REVISION, RAW_DIR, ROOT, SPLIT_FILES


def main():
    for split, name in SPLIT_FILES.items():
        hf_hub_download(DATASET, name, repo_type="dataset",
                               revision=DATASET_REVISION, local_dir=RAW_DIR)
        size_mb = (RAW_DIR / name).stat().st_size / 1e6
        print(f"[ OK  ] {split}: {(RAW_DIR / name).relative_to(ROOT).as_posix()} ({size_mb:.1f} MB)")


if __name__ == "__main__":
    main()
