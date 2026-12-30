# E-Commerce Retention Analysis (Olist Brazilian Dataset)

End-to-end customer retention, cohort analysis, and RFM segmentation built on the **Olist Brazilian E-Commerce Public Dataset** (Kaggle) using **PostgreSQL 16** (joins, CTEs, and window functions), **Tableau / Power BI**, and an interactive self-contained HTML dashboard.

---

## Key Results (Delivered Orders: Sep 2016 – Aug 2018)

| Metric | Observed Value |
|---|---|
| Total Orders / Delivered Orders | `99,441` / `96,478` |
| Unique Delivered Customers (`customer_unique_id`) | `93,358` |
| Total Delivered Revenue | `R$ 15,422,605.23` |
| Repeat Customers (`2+` orders) | `2,801` (`3.00%`) |
| Single-Order Customers | `90,557` (`97.00%`) |
| Median / Mean Time Between Repeat Orders | `29.5` days / `79.2` days |
| Weighted Month-1 Retention (2017–2018 Cohorts) | `0.48%` |
| On-Time vs. Late Delivery Avg Review Score | `4.29 ★` vs. `2.56 ★` (`-1.73 ★`) |
| On-Time vs. Late Delivery Repeat Rate | `3.04%` vs. `2.52%` (`-17.1%` relative) |

### Strategic Recommendations
See [`docs/recommendations.md`](docs/recommendations.md) for the full write-up:
1. **Convert `Recent High-Value One-Timers` within the 30-day window** (`14,392` customers, `28.20%` of revenue, avg LTV `R$ 302.21`) using Day 14–30 post-delivery lifecycle offers focused on high-repeat categories (`furniture_decor` `4.61%`, `bed_bath_table` `4.42%`, `sports_leisure` `3.79%`).
2. **Protect `Champions` & win back `At-Risk Repeat Buyers`** (`983` Champions with avg LTV `R$ 372.91` and `989` At-Risk Repeat Buyers with avg LTV `R$ 291.77`, `4.21 ★`) via VIP shipping/installment perks.
3. **Gate promotions behind delivery recovery in high-delay lanes** (`RJ` `13.48%` late, `BA` `14.06%` late, `Loyal Repeat Buyers` `16.41%` late) before running discount campaigns.

---

## Project Structure

```text
E-Commerce Retention Analysis/
├── dashboard/
│   ├── olist_retention_dashboard.html  # Self-contained interactive HTML dashboard
│   └── olist_retention.twb             # Tableau workbook linked to data/exports/*.csv
├── data/
│   ├── raw/                            # Kaggle Olist CSVs (gitignored)
│   └── exports/
│       └── analysis_report.txt         # Verified PostgreSQL summary output (CSVs gitignored)
├── docs/
│   ├── dashboard_spec.md               # Power BI / Tableau data model, KPIs & DAX measures
│   └── recommendations.md              # Executive summary & 3 targeting recommendations
├── scripts/
│   ├── build_dashboard.ps1             # Builds dashboard/olist_retention_dashboard.html from exports
│   ├── export_views.py                 # Optional Python CSV exporter
│   └── load_olist.py                   # Optional Python CSV loader
├── sql/
│   ├── 01_schema.sql                   # PostgreSQL raw.* tables and indexes
│   ├── 02_load_data.sql                # PostgreSQL COPY loader for all 9 Olist CSVs
│   ├── 03_cohort_retention.sql         # Monthly cohort retention & repeat-interval views
│   ├── 04_customer_segmentation.sql    # Order fact & RFM segmentation views
│   └── 05_analysis_queries.sql         # Delivery, category, state driver views & integrity checks
├── .env.example                        # Database connection template
├── .gitignore
├── docker-compose.yml                  # PostgreSQL 16 container setup
├── LICENSE
├── requirements.txt
└── README.md
```

---

## Reproducing the Pipeline

### 1. Download the Dataset
Download the **Brazilian E-Commerce Public Dataset by Olist** (`olistbr/brazilian-ecommerce`) from Kaggle and place the 9 CSVs into `data/raw/`.

### 2. Start PostgreSQL (Docker)
```powershell
Copy-Item .env.example .env
docker compose up -d
```

### 3. Load Data & Run Analytical SQL
```powershell
docker exec -i olist_postgres psql -v ON_ERROR_STOP=1 -U olist_user -d olist_retention -f /sql/01_schema.sql
docker exec -i olist_postgres psql -v ON_ERROR_STOP=1 -U olist_user -d olist_retention -f /sql/02_load_data.sql
docker exec -i olist_postgres psql -v ON_ERROR_STOP=1 -U olist_user -d olist_retention -f /sql/03_cohort_retention.sql
docker exec -i olist_postgres psql -v ON_ERROR_STOP=1 -U olist_user -d olist_retention -f /sql/04_customer_segmentation.sql
docker exec -i olist_postgres psql -v ON_ERROR_STOP=1 -U olist_user -d olist_retention -f /sql/05_analysis_queries.sql
```
*(Alternatively, use `scripts/load_olist.py` and `scripts/export_views.py` with Python + `psycopg`.)*

### 4. View Dashboards
- **Browser (no BI install needed)**: Open `dashboard/olist_retention_dashboard.html` directly, or regenerate it from `data/exports/*.csv` using `powershell -ExecutionPolicy Bypass -File scripts/build_dashboard.ps1`.
- **Tableau / Power BI**: Export `analytics.vw_*` views to `data/exports/*.csv`, then open `dashboard/olist_retention.twb` in Tableau or connect Power BI Desktop to `localhost:5432` following [`docs/dashboard_spec.md`](docs/dashboard_spec.md).

---

## Key Olist Data Gotchas Handled in SQL
1. **`customer_unique_id` vs `customer_id`**: Olist generates a new `customer_id` per order; retention and RFM group on `customer_unique_id`.
2. **Multi-row payments & items**: `order_items` and `order_payments` are pre-aggregated by `order_id` before joining to prevent revenue fan-out.
3. **Non-unique `review_id` & `geolocation` prefixes**: Raw tables avoid brittle unique constraints on those columns; `order_reviews` is aggregated per `order_id`.
4. **Missing English category translations**: Unmapped categories (e.g., `pc_gamer`) are preserved via `LEFT JOIN` + `COALESCE`.
5. **UTF-8 BOM in `product_category_name_translation.csv`**: Strip any leading BOM before running `COPY` if loading fresh CSVs.
