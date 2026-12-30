-- ============================================================================
-- Analytical Queries & Driver Views (Delivery Impact, Categories, States)
-- ============================================================================
-- Run after 03_cohort_retention.sql and 04_customer_segmentation.sql.
-- ============================================================================

-- View: First-order experience vs. future repeat purchase propensity
CREATE OR REPLACE VIEW analytics.vw_first_order_retention_drivers AS
WITH first_orders AS (
    SELECT
        t.customer_unique_id,
        t.order_id AS first_order_id,
        t.cohort_month,
        t.total_customer_orders,
        CASE WHEN t.total_customer_orders >= 2 THEN 1 ELSE 0 END AS is_repeat_customer,
        f.customer_state,
        f.primary_category_english,
        f.primary_payment_type,
        f.order_revenue AS first_order_revenue,
        f.is_late_delivery AS first_order_late,
        f.actual_delivery_days AS first_order_delivery_days,
        f.avg_review_score AS first_order_review_score
    FROM analytics.vw_customer_order_timeline AS t
    INNER JOIN analytics.vw_order_fact AS f
        ON t.order_id = f.order_id
    WHERE t.order_sequence = 1
)
SELECT * FROM first_orders;


-- View: Category-level acquisition, revenue, and repeat purchase rate
CREATE OR REPLACE VIEW analytics.vw_category_retention AS
SELECT
    primary_category_english AS category_english,
    COUNT(*) AS acquired_customers,
    SUM(is_repeat_customer) AS repeat_customers,
    ROUND(100.0 * SUM(is_repeat_customer) / NULLIF(COUNT(*), 0), 2) AS repeat_rate_pct,
    SUM(first_order_revenue)::numeric(14, 2) AS first_order_revenue_total,
    ROUND(AVG(first_order_revenue), 2) AS avg_first_order_value,
    ROUND(AVG(first_order_review_score), 2) AS avg_review_score,
    ROUND(100.0 * SUM(first_order_late) / NULLIF(COUNT(*), 0), 2) AS late_delivery_pct
FROM analytics.vw_first_order_retention_drivers
GROUP BY primary_category_english
ORDER BY acquired_customers DESC;


-- View: State-level customer acquisition, revenue, and repeat purchase rate
CREATE OR REPLACE VIEW analytics.vw_state_retention AS
SELECT
    customer_state,
    COUNT(*) AS acquired_customers,
    SUM(is_repeat_customer) AS repeat_customers,
    ROUND(100.0 * SUM(is_repeat_customer) / NULLIF(COUNT(*), 0), 2) AS repeat_rate_pct,
    SUM(first_order_revenue)::numeric(14, 2) AS first_order_revenue_total,
    ROUND(AVG(first_order_revenue), 2) AS avg_first_order_value,
    ROUND(AVG(first_order_review_score), 2) AS avg_review_score,
    ROUND(AVG(first_order_delivery_days), 1) AS avg_delivery_days,
    ROUND(100.0 * SUM(first_order_late) / NULLIF(COUNT(*), 0), 2) AS late_delivery_pct
FROM analytics.vw_first_order_retention_drivers
GROUP BY customer_state
ORDER BY acquired_customers DESC;


-- ============================================================================
-- Summary Outputs & Verification Checks
-- ============================================================================

-- 1. Order status distribution & date range
SELECT
    order_status,
    COUNT(*) AS order_count,
    MIN(order_purchase_timestamp)::date AS min_date,
    MAX(order_purchase_timestamp)::date AS max_date
FROM raw.orders
GROUP BY order_status
ORDER BY order_count DESC;

-- 2. Repeat purchase summary
SELECT * FROM analytics.vw_repeat_purchase_summary;

-- 3. Order frequency distribution per unique customer
WITH cust_orders AS (
    SELECT customer_unique_id, MAX(total_customer_orders) AS order_count
    FROM analytics.vw_customer_order_timeline
    GROUP BY customer_unique_id
)
SELECT
    CASE WHEN order_count >= 4 THEN '4+' ELSE order_count::text END AS orders_bucket,
    COUNT(*) AS customer_count,
    ROUND(100.0 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0), 2) AS pct_of_customers
FROM cust_orders
GROUP BY 1
ORDER BY 1;

-- 4. Average retention by cohort month index (Months 0..12)
SELECT
    cohort_index,
    COUNT(*) AS cohorts_observed,
    SUM(active_customers) AS total_active_customers,
    ROUND(AVG(retention_rate_pct), 2) AS avg_retention_rate_pct
FROM analytics.vw_cohort_retention
WHERE cohort_index <= 12
GROUP BY cohort_index
ORDER BY cohort_index;

-- 5. RFM Segment Summary
SELECT * FROM analytics.vw_segment_summary;

-- 6. Delivery timeliness impact on first-order review & repeat purchase rate
SELECT
    CASE WHEN first_order_late = 1 THEN 'Late Delivery' ELSE 'On-Time Delivery' END AS delivery_timeliness,
    COUNT(*) AS customers,
    ROUND(AVG(first_order_review_score), 2) AS avg_review_score,
    SUM(is_repeat_customer) AS repeat_customers,
    ROUND(100.0 * SUM(is_repeat_customer) / NULLIF(COUNT(*), 0), 2) AS repeat_rate_pct
FROM analytics.vw_first_order_retention_drivers
GROUP BY 1
ORDER BY 1;

-- 7. Top 15 categories by acquired customers
SELECT * FROM analytics.vw_category_retention LIMIT 15;

-- 8. Top 10 states by acquired customers
SELECT * FROM analytics.vw_state_retention LIMIT 10;

-- 9. Integrity checks (fan-out & nulls)
SELECT
    (SELECT COUNT(*) FROM analytics.vw_customer_rfm_segments WHERE customer_unique_id IS NULL) AS null_customers,
    (SELECT ROUND(SUM(order_revenue), 2) FROM analytics.vw_order_fact) AS fact_delivered_revenue,
    (
        SELECT ROUND(SUM(op.payment_value), 2)
        FROM raw.order_payments AS op
        INNER JOIN raw.orders AS o ON op.order_id = o.order_id
        WHERE o.order_status = 'delivered'
    ) AS raw_delivered_payment_revenue;
