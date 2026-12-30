# Power BI / Tableau Dashboard Specification

## 1. Data Connection
- **Power BI Desktop**: Use **Get Data -> PostgreSQL database** (`localhost:5432`, database `olist_retention`) and import:
  - `analytics.vw_cohort_retention`
  - `analytics.vw_repeat_purchase_summary`
  - `analytics.vw_customer_rfm_segments`
  - `analytics.vw_segment_summary`
  - `analytics.vw_order_fact`
- **Tableau Public (free)**: Run `python scripts/export_views.py` and connect to the generated CSV files in `data/exports/`.

## 2. Recommended Relationships
- `vw_customer_rfm_segments[customer_unique_id]` (1) -> `vw_order_fact[customer_unique_id]` (*)
- Keep `vw_cohort_retention` as a pre-aggregated analytical table for the Cohort Heatmap visual (or link `cohort_month` to a Date dimension if slicing by acquisition month).

## 3. Suggested Page Layout (2-Page Executive Report)

### Page 1: Cohort Retention & Repeat Purchase Health
1. **Top KPI Cards**:
   - Total Unique Customers (`DISTINCTCOUNT(vw_customer_rfm_segments[customer_unique_id])`)
   - Repeat Purchase Rate % (`DIVIDE(Repeat Customers, Total Unique Customers)`)
   - Median Days to 2nd Order (from `vw_repeat_purchase_summary`)
   - Total Delivered Revenue (`SUM(vw_order_fact[order_revenue])`)
2. **Cohort Retention Matrix (Heatmap)**:
   - Rows: `cohort_label` (`YYYY-MM`)
   - Columns: `cohort_index` (`0, 1, 2, ... 12`)
   - Values: `retention_rate_pct` (apply conditional color formatting; optionally filter `cohort_index > 0` on a second view so Month 0's `100%` does not wash out Months 1–12!)
3. **Retention Decay Line Chart**:
   - X-axis: `cohort_index` (Months Since First Order)
   - Y-axis: Average `retention_rate_pct`
   - Legend: Acquisition quarter or top cohorts
4. **Delivery Experience vs. Repeat Behavior**:
   - Compare `repeat_purchase_rate` or `avg_review_score` split by `is_late_delivery` (`On-Time` vs `Late`).

### Page 2: Customer RFM Segmentation & Targeting
1. **Segment Mix Treemap / Bar Chart** (`vw_segment_summary`):
   - Compare `pct_of_customers` vs `pct_of_revenue` per `customer_segment`.
2. **RFM Scatter / Bubble Plot**:
   - X-axis: `avg_recency_days`
   - Y-axis: `avg_ltv`
   - Bubble Size: `customer_count`
   - Color: `customer_segment`
3. **Top Categories & States by Segment**:
   - Stacked bar of `latest_category_english` and `customer_state` (`SP`, `RJ`, `MG`, etc.) filtered to high-priority segments (`Recent High-Value One-Timers`, `At-Risk Repeat Buyers`, `Champions`).
4. **Interactive Slicers**:
   - `customer_state`, `latest_category_english`, `latest_payment_type`, `customer_segment`.

## 4. Helpful Power BI DAX Measures
```dax
Total Customers = DISTINCTCOUNT(vw_customer_rfm_segments[customer_unique_id])

Repeat Customers =
CALCULATE(
    DISTINCTCOUNT(vw_customer_rfm_segments[customer_unique_id]),
    vw_customer_rfm_segments[frequency_orders] >= 2
)

Repeat Rate % = DIVIDE([Repeat Customers], [Total Customers], 0)

Total Revenue = SUM(vw_order_fact[order_revenue])

Avg Customer LTV = DIVIDE([Total Revenue], [Total Customers], 0)
```
