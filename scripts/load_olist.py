"""Load the 9 Olist Kaggle CSV files into PostgreSQL using COPY FROM STDIN."""

from __future__ import annotations

import os
from pathlib import Path
import sys

import psycopg
from dotenv import load_dotenv

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = PROJECT_ROOT / "data" / "raw"

# Load order respects foreign key dependencies in sql/01_schema.sql
LOAD_PLAN: list[tuple[str, str]] = [
    ("raw.customers", "olist_customers_dataset.csv"),
    ("raw.orders", "olist_orders_dataset.csv"),
    ("raw.products", "olist_products_dataset.csv"),
    ("raw.sellers", "olist_sellers_dataset.csv"),
    ("raw.order_items", "olist_order_items_dataset.csv"),
    ("raw.order_payments", "olist_order_payments_dataset.csv"),
    ("raw.order_reviews", "olist_order_reviews_dataset.csv"),
    ("raw.geolocation", "olist_geolocation_dataset.csv"),
    ("raw.product_category_name_translation", "product_category_name_translation.csv"),
]


def get_dsn() -> str:
    load_dotenv(PROJECT_ROOT / ".env")
    host = os.getenv("POSTGRES_HOST", "localhost")
    port = os.getenv("POSTGRES_PORT", "5432")
    db = os.getenv("POSTGRES_DB", "olist_retention")
    user = os.getenv("POSTGRES_USER", "olist_user")
    password = os.getenv("POSTGRES_PASSWORD", "olist_password")
    return f"host={host} port={port} dbname={db} user={user} password={password}"


def verify_csv_files() -> list[str]:
    missing = [csv_name for _, csv_name in LOAD_PLAN if not (RAW_DIR / csv_name).is_file()]
    return missing


def main() -> int:
    missing = verify_csv_files()
    if missing:
        print(f"Missing CSV files in {RAW_DIR}:", file=sys.stderr)
        for name in missing:
            print(f"  - {name}", file=sys.stderr)
        print(
            "\nDownload 'olistbr/brazilian-ecommerce' from Kaggle and extract all 9 CSVs into data/raw/.",
            file=sys.stderr,
        )
        return 1

    schema_sql = (PROJECT_ROOT / "sql" / "01_schema.sql").read_text(encoding="utf-8")

    with psycopg.connect(get_dsn()) as conn:
        with conn.cursor() as cur:
            print("Applying sql/01_schema.sql...")
            cur.execute(schema_sql)

            for table_name, csv_name in LOAD_PLAN:
                csv_path = RAW_DIR / csv_name
                print(f"Loading {csv_name} -> {table_name}...")
                copy_sql = f"COPY {table_name} FROM STDIN WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')"
                with csv_path.open("rb") as fh:
                    with cur.copy(copy_sql) as copy:
                        while chunk := fh.read(1024 * 1024):
                            copy.write(chunk)

                cur.execute(f"SELECT COUNT(*) FROM {table_name}")
                count = cur.fetchone()[0]
                print(f"  Loaded {count:,} rows into {table_name}")

        conn.commit()

    print("\nAll Olist tables loaded successfully.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
