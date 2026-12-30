-- ============================================================================
-- Cohort Retention & Repeat Purchase Analysis (PostgreSQL Joins & Window Funcs)
-- ============================================================================
-- Scope: Delivered orders only (excludes canceled/unavailable/in-flight orders).
-- Key Identity Rule: Tracks repeat behavior on c.customer_unique_id (not
-- o.customer_id, which Olist generates uniquely per order).
-- ============================================================================

CREATE OR REPLACE VIEW analytics.vw_customer_order_timeline AS
WITH delivered_orders AS (
    SELECT
        c.customer_unique_id,
        c.customer_state,
        c.customer_city,
        o.order_id,
        o.order_purchase_timestamp,
        DATE_TRUNC('month', o.order_purchase_timestamp)::date AS order_month
    FROM raw.orders AS o
    INNER JOIN raw.customers AS c
        ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
)
SELECT
    customer_unique_id,
    customer_state,
    customer_city,
    order_id,
    order_purchase_timestamp,
    order_month,
    MIN(order_month) OVER (
        PARTITION BY customer_unique_id
    ) AS cohort_month,
    ROW_NUMBER() OVER (
        PARTITION BY customer_unique_id
        ORDER BY order_purchase_timestamp, order_id
    ) AS order_sequence,
    COUNT(*) OVER (
        PARTITION BY customer_unique_id
    ) AS total_customer_orders,
    LAG(order_purchase_timestamp) OVER (
        PARTITION BY customer_unique_id
        ORDER BY order_purchase_timestamp, order_id
    ) AS previous_order_timestamp,
    ROUND(
        EXTRACT(
            EPOCH FROM (
                order_purchase_timestamp
                - LAG(order_purchase_timestamp) OVER (
                    PARTITION BY customer_unique_id
                    ORDER BY order_purchase_timestamp, order_id
                )
            )
        ) / 86400.0,
        2
    ) AS days_since_previous_order,
    (
        EXTRACT(YEAR FROM AGE(
            order_month,
            MIN(order_month) OVER (PARTITION BY customer_unique_id)
        )) * 12
        + EXTRACT(MONTH FROM AGE(
            order_month,
            MIN(order_month) OVER (PARTITION BY customer_unique_id)
        ))
    )::int AS cohort_index
FROM delivered_orders;


CREATE OR REPLACE VIEW analytics.vw_cohort_retention AS
WITH cohort_activity AS (
    SELECT
        cohort_month,
        cohort_index,
        COUNT(DISTINCT customer_unique_id) AS active_customers
    FROM analytics.vw_customer_order_timeline
    GROUP BY cohort_month, cohort_index
),
cohort_with_size AS (
    SELECT
        cohort_month,
        cohort_index,
        active_customers,
        FIRST_VALUE(active_customers) OVER (
            PARTITION BY cohort_month
            ORDER BY cohort_index
        ) AS cohort_size
    FROM cohort_activity
)
SELECT
    cohort_month,
    TO_CHAR(cohort_month, 'YYYY-MM') AS cohort_label,
    cohort_index,
    cohort_size,
    active_customers,
    ROUND(100.0 * active_customers / NULLIF(cohort_size, 0), 2) AS retention_rate_pct
FROM cohort_with_size
ORDER BY cohort_month, cohort_index;


CREATE OR REPLACE VIEW analytics.vw_repeat_purchase_summary AS
WITH customer_level AS (
    SELECT
        customer_unique_id,
        MAX(total_customer_orders) AS order_count,
        MIN(cohort_month) AS cohort_month
    FROM analytics.vw_customer_order_timeline
    GROUP BY customer_unique_id
),
repeat_intervals AS (
    SELECT
        days_since_previous_order
    FROM analytics.vw_customer_order_timeline
    WHERE order_sequence > 1
      AND days_since_previous_order IS NOT NULL
)
SELECT
    (SELECT COUNT(*) FROM customer_level) AS total_unique_customers,
    (SELECT COUNT(*) FROM customer_level WHERE order_count >= 2) AS repeat_customers,
    ROUND(
        100.0
        * (SELECT COUNT(*) FROM customer_level WHERE order_count >= 2)
        / NULLIF((SELECT COUNT(*) FROM customer_level), 0),
        2
    ) AS repeat_purchase_rate_pct,
    (SELECT ROUND(AVG(days_since_previous_order), 1) FROM repeat_intervals) AS avg_days_between_orders,
    (
        SELECT ROUND(
            PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY days_since_previous_order)::numeric,
            1
        )
        FROM repeat_intervals
    ) AS median_days_between_orders;
