# Olist E-Commerce Retention Analysis — Executive Summary & Recommendations

All figures below come directly from PostgreSQL queries (`sql/03_cohort_retention.sql`, `sql/04_customer_segmentation.sql`, and `sql/05_analysis_queries.sql`) executed on the 9 Olist CSV tables (`99,441` total orders; `96,478` delivered orders spanning `2016-09-15` to `2018-08-29`).

---

## Key Empirical Findings

- **Single-order skew**: Out of **`93,358`** unique delivered customers (`customer_unique_id`), only **`2,801`** (**`3.00%`**) placed `2+` delivered orders (`2,573` placed `2`, `181` placed `3`, and `47` placed `4+`), while **`90,557` (`97.00%`)** bought once.
- **Short repeat-purchase window**: Among repeat buyers, the **median interval between orders is `29.5` days** (`mean = 79.2` days). Across the 2017–2018 monthly cohorts (`2017-01` through `2018-07`), weighted Month-1 retention averages **`0.48%`** (peaking at `0.72%` in `2017-10`) and flattens to `~0.2%–0.3%` in Months 2–12. *(Note: the unweighted average in Query 4 is `5.45%` because the tiny `2016-12` cohort had `1` customer who reordered in Month 1.)*
- **Revenue concentration**: Total delivered revenue is **R\$ `15,422,605.23`**. Just two high-spend one-timer segments—`Recent High-Value One-Timers` (`15.42%` of customers, **R\$ `4,349,461.70` / `28.20%`**) and `Lost High-Value Buyers` (`14.76%`, **R\$ `4,234,903.39` / `27.46%`**)—account for **`55.66%`** of total revenue.
- **Delivery delays severely damage satisfaction & repeat rate**: Customers whose first order arrived late (`7,605` customers) gave an average review score of **`2.56`★** (vs. **`4.29`★** for `85,753` on-time customers) and repeated at **`2.52%`** (vs. **`3.04%`** on-time—a `17.1%` relative drop).

---

## Recommendations: Which Customers to Target & Why

### 1. Target `Recent High-Value One-Timers` Within the 30-Day Second-Purchase Window
- **Target Segment**: `Recent High-Value One-Timers` (`14,392` customers, `15.42%` of base, **R\$ `4,349,461.70` / `28.20%` of revenue**, avg LTV **R\$ `302.21`**, avg recency `91.8` days, avg review `4.13`★).
- **Why Target Them**: Half of all Olist repeat purchases happen within **`29.5` days**, after which cohort retention drops sharply (`<0.4%` from Month 2 onward). Unlike `Lost High-Value Buyers` (avg recency `394.3` days), these high-spending buyers recently had a positive initial purchase (`4.13`★) and represent the highest-leverage conversion pool before they churn into `High-Spend Cooling Down` (`6,928` customers, `3.87`★).
- **Recommended Action**: Launch an automated Day 14–30 post-delivery lifecycle campaign (category-matched cross-sell bundles or time-bound second-order voucher) prioritized for high-repeat acquisition categories such as **`furniture_decor`** (`4.61%` repeat rate), **`bed_bath_table`** (`4.42%`), **`sports_leisure`** (`3.79%`), and **`fashion_bags_accessories`** (`5.67%`), rather than low-repeat one-off categories like `electronics` (`1.63%`).
- **Primary KPI**: Lift 60-day second-purchase conversion rate for `Recent High-Value One-Timers` above the `3.00%` marketplace baseline.

### 2. Protect `Champions` & Run a Focused Win-Back on `At-Risk Repeat Buyers`
- **Target Segments**:
  - `At-Risk Repeat Buyers`: `989` customers (`1.06%`), **R\$ `288,562.42`**, avg LTV **R\$ `291.77`**, avg orders `2.08`, avg review `4.21`★, avg recency `382.7` days.
  - `Champions`: `983` customers (`1.05%`), **R\$ `366,574.84`**, avg LTV **R\$ `372.91`** (highest in the marketplace—**`5.1x`** the `Hibernating / Low-Value` LTV of R\$ `72.71`), avg orders `2.18`, avg review `4.28`★.
- **Why Target Them**: Repeat buyers (`2,801` total) have already overcome marketplace trust friction and consistently spend 3x–5x more than low-value one-timers, with high satisfaction (`4.21–4.28`★). Retaining or reactivating a proven repeat buyer is far more cost-effective than re-acquiring cold traffic.
- **Recommended Action**: Enroll `Champions` and `Loyal Repeat Buyers` (`829` customers, avg LTV R\$ `252.38`) in a lightweight VIP tier (e.g., free shipping threshold or interest-free installment perks), and send a personalized "We miss you" incentive exclusively to `At-Risk Repeat Buyers` who left `4–5`★ reviews.
- **Primary KPI**: Reactivation rate of `At-Risk Repeat Buyers` within 60 days and annual retention of `Champions`.

### 3. Gate Promotions Behind Delivery Recovery in High-Delay Corridors (`RJ`, `BA`, `Loyal Repeat Buyers`)
- **Target Cohort / Segments**: First-time and repeat buyers experiencing late deliveries—especially **`Loyal Repeat Buyers`** (`16.41%` late delivery) and **`High-Spend Cooling Down`** (`13.31%` late delivery, `3.87`★)—concentrated in high-delay states like **`RJ`** (`11,913` customers, **`13.48%` late**, `15.3` avg delivery days, `3.96`★) and **`BA`** (`3,158` customers, **`14.06%` late**, `19.4` avg delivery days, `3.93`★), compared to `SP` (`5.92%` late, `8.8` days, `4.24`★).
- **Why Target Them Differently**: Sending standard discount emails to customers whose delivery was late (`2.56`★ avg review, `2.52%` repeat rate) wastes margin because fulfillment—not price—broke trust. Notably, `RJ` actually has strong underlying repeat demand (`3.27%` repeat rate, higher than `SP`'s `3.11%`) despite `13.48%` late deliveries.
- **Recommended Action**: Suppress standard promotional blasts for any customer with `is_late_delivery = 1` or `review_score <= 2` until an automated service-recovery apology/credit is triggered, and tighten carrier/seller SLA buffers on `RJ` and Northeast (`BA`, `CE`, `MA`) lanes.
- **Primary KPI**: Reduction in `late_delivery_pct` in `RJ`/`BA` toward `SP`/`MG` levels (`~6%`) and recovery in 90-day repeat rate among delayed cohorts.
