"""Export analytics.* PostgreSQL views to CSV files for Tableau Public or Power BI."""

from __future__ import annotations

import os
from pathlib import Path

import psycopg
from dotenv import load_dotenv

PROJECT_ROOT = Path(__file__).resolve().parent.parent
EXPORTS_DIR = PROJECT_ROOT / "data" / "exports"

VIEWS_TO_EXPORT = [
    "vw_cohort_retention",
    "vw_repeat_purchase_summary",
    "vw_customer_rfm_segments",
    "vw_segment_summary",
    "vw_order_fact",
    "vw_category_retention",
    "vw_state_retention",
]


def get_dsn() -> str:
    load_dotenv(PROJECT_ROOT / ".env")
    host = os.getenv("POSTGRES_HOST", "localhost")
    port = os.getenv("POSTGRES_PORT", "5432")
    db = os.getenv("POSTGRES_DB", "olist_retention")
    user = os.getenv("POSTGRES_USER", "olist_user")
    password = os.getenv("POSTGRES_PASSWORD", "olist_password")
    return f"host={host} port={port} dbname={db} user={user} password={password}"


def main() -> int:
    EXPORTS_DIR.mkdir(parents=True, exist_ok=True)
    with psycopg.connect(get_dsn()) as conn:
        with conn.cursor() as cur:
            for view_name in VIEWS_TO_EXPORT:
                out_path = EXPORTS_DIR / f"{view_name}.csv"
                print(f"Exporting analytics.{view_name} -> {out_path}...")
                copy_sql = f"COPY (SELECT * FROM analytics.{view_name}) TO STDOUT WITH (FORMAT csv, HEADER true)"
                with out_path.open("wb") as fh:
                    with cur.copy(copy_sql) as copy:
                        for data in copy:
                            fh.write(data)
    print("\nExport complete.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
