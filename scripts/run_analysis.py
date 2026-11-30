"""
Step 5. Research queries: runs queries/analysis/*.sql (read-only) -> results/analysis/.

    uv run scripts/run_analysis.py
"""

import sys

from common import run_query_dir

if __name__ == "__main__":
    sys.exit(1 if run_query_dir("analysis") else 0)
