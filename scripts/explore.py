"""
Step 4. Exploratory analysis: runs queries/explore/*.sql (read-only) -> results/explore/.

    uv run scripts/explore.py
"""

import sys

from common import run_query_dir

if __name__ == "__main__":
    sys.exit(1 if run_query_dir("explore") else 0)
