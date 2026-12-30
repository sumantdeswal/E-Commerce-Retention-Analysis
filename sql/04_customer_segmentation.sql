-- ============================================================================
-- Order Fact & RFM Customer Segmentation (PostgreSQL Joins & Window Functions)
-- ============================================================================
-- Pre-aggregates payments, items, and reviews at order_id grain before joining
-- to prevent fan-out / double-counting of revenue.
-- ============================================================================

CREATE OR REPLACE VIEW analytics.vw_order_fact AS
WITH items_agg AS (
    SELECT
        oi.order_id,
        COUNT(*) AS item_count,
        SUM(oi.price) AS items_subtotal,
        SUM(oi.freight_value) AS freight_total,
        SUM(oi.price + oi.freight_value) AS gross_order_value,
        -- Pick the highest-priced item's category as the primary order category
        (
            ARRAY_AGG(
                COALESCE(t.product_category_name_english, p.product_category_name, 'uncategorized')
                ORDER BY oi.price DESC, oi.order_item_id ASC
            )
        )[1] AS primary_category_english
    FROM raw.order_items AS oi
    INNER JOIN raw.products AS p
        ON oi.product_id = p.product_id
    LEFT JOIN raw.product_category_name_translation AS t
        ON p.product_category_name = t.product_category_name
    GROUP BY oi.order_id
),
payments_agg AS (
    SELECT
        op.order_id,
        SUM(op.payment_value) AS payment_total,
        MAX(op.payment_installments) AS max_installments,
        (
            ARRAY_AGG(op.payment_type ORDER BY op.payment_value DESC, op.payment_sequential ASC)
        )[1] AS primary_payment_type
    FROM raw.order_payments AS op
    GROUP BY op.order_id
),
reviews_agg AS (
    SELECT
        r.order_id,
        ROUND(AVG(r.review_score)::numeric, 2) AS avg_review_score
    FROM raw.order_reviews AS r
    GROUP BY r.order_id
)
SELECT
    o.order_id,
    c.customer_unique_id,
    c.customer_state,
    c.customer_city,
    o.order_status,
    o.order_purchase_timestamp,
    DATE_TRUNC('month', o.order_purchase_timestamp)::date AS order_month,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
    CASE
        WHEN o.order_delivered_customer_date IS NOT NULL
         AND o.order_estimated_delivery_date IS NOT NULL
         AND o.order_delivered_customer_date > o.order_estimated_delivery_date
        THEN 1
        ELSE 0
    END AS is_late_delivery,
    ROUND(
        EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0,
        2
    ) AS actual_delivery_days,
    COALESCE(ia.item_count, 0) AS item_count,
    COALESCE(ia.items_subtotal, 0)::numeric(12, 2) AS items_subtotal,
    COALESCE(ia.freight_total, 0)::numeric(12, 2) AS freight_total,
    COALESCE(pa.payment_total, ia.gross_order_value, 0)::numeric(12, 2) AS order_revenue,
    pa.primary_payment_type,
    COALESCE(pa.max_installments, 1) AS max_installments,
    COALESCE(ia.primary_category_english, 'uncategorized') AS primary_category_english,
    ra.avg_review_score
FROM raw.orders AS o
INNER JOIN raw.customers AS c
    ON o.customer_id = c.customer_id
LEFT JOIN items_agg AS ia
    ON o.order_id = ia.order_id
LEFT JOIN payments_agg AS pa
    ON o.order_id = pa.order_id
LEFT JOIN reviews_agg AS ra
    ON o.order_id = ra.order_id
WHERE o.order_status = 'delivered';


CREATE OR REPLACE VIEW analytics.vw_customer_rfm_segments AS
WITH dataset_ref AS (
    SELECT MAX(order_purchase_timestamp)::date + 1 AS reference_date
    FROM analytics.vw_order_fact
),
customer_metrics AS (
    SELECT
        f.customer_unique_id,
        MAX(f.customer_state) AS customer_state,
        MAX(f.customer_city) AS customer_city,
        (
            ARRAY_AGG(f.primary_category_english ORDER BY f.order_purchase_timestamp DESC)
        )[1] AS latest_category_english,
        (
            ARRAY_AGG(f.primary_payment_type ORDER BY f.order_purchase_timestamp DESC)
        )[1] AS latest_payment_type,
        MIN(f.order_purchase_timestamp)::date AS first_order_date,
        MAX(f.order_purchase_timestamp)::date AS last_order_date,
        (
            (SELECT reference_date FROM dataset_ref)
            - MAX(f.order_purchase_timestamp)::date
        ) AS recency_days,
        COUNT(DISTINCT f.order_id) AS frequency_orders,
        SUM(f.order_revenue)::numeric(12, 2) AS monetary_value,
        ROUND(AVG(f.order_revenue), 2) AS avg_order_value,
        ROUND(AVG(f.avg_review_score), 2) AS avg_review_score,
        SUM(f.is_late_delivery) AS late_delivery_orders,
        ROUND(AVG(f.actual_delivery_days), 1) AS avg_delivery_days
    FROM analytics.vw_order_fact AS f
    GROUP BY f.customer_unique_id
),
rfm_scored AS (
    SELECT
        *,
        -- Recency: 5 = most recent, 1 = least recent
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
        -- Frequency: explicit repeat-buyer tiers because ~97% of Olist buyers have 1 order
        CASE
            WHEN frequency_orders >= 4 THEN 5
            WHEN frequency_orders = 3 THEN 4
            WHEN frequency_orders = 2 THEN 3
            ELSE 1
        END AS f_score,
        -- Monetary: 5 = top 20% spenders, 1 = bottom 20% spenders
        NTILE(5) OVER (ORDER BY monetary_value ASC) AS m_score,
        ROUND((PERCENT_RANK() OVER (ORDER BY monetary_value ASC) * 100)::numeric, 1) AS monetary_percentile
    FROM customer_metrics
)
SELECT
    customer_unique_id,
    customer_state,
    customer_city,
    latest_category_english,
    latest_payment_type,
    first_order_date,
    last_order_date,
    recency_days,
    frequency_orders,
    monetary_value,
    avg_order_value,
    avg_review_score,
    late_delivery_orders,
    avg_delivery_days,
    r_score,
    f_score,
    m_score,
    (r_score::text || f_score::text || m_score::text) AS rfm_cell,
    (r_score + f_score + m_score) AS rfm_total_score,
    monetary_percentile,
    CASE
        WHEN frequency_orders >= 2 AND r_score >= 4 AND m_score >= 4 THEN 'Champions'
        WHEN frequency_orders >= 2 AND r_score >= 3 THEN 'Loyal Repeat Buyers'
        WHEN frequency_orders >= 2 AND r_score <= 2 THEN 'At-Risk Repeat Buyers'
        WHEN frequency_orders = 1 AND r_score >= 4 AND m_score >= 4 THEN 'Recent High-Value One-Timers'
        WHEN frequency_orders = 1 AND r_score >= 4 THEN 'Recent One-Timers'
        WHEN frequency_orders = 1 AND r_score = 3 AND m_score >= 4 THEN 'High-Spend Cooling Down'
        WHEN frequency_orders = 1 AND r_score = 3 THEN 'Needs Attention'
        WHEN frequency_orders = 1 AND r_score <= 2 AND m_score >= 4 THEN 'Lost High-Value Buyers'
        ELSE 'Hibernating / Low-Value'
    END AS customer_segment
FROM rfm_scored;


CREATE OR REPLACE VIEW analytics.vw_segment_summary AS
WITH segment_agg AS (
    SELECT
        customer_segment,
        COUNT(*) AS customer_count,
        SUM(monetary_value) AS total_revenue,
        ROUND(AVG(monetary_value), 2) AS avg_ltv,
        ROUND(AVG(recency_days), 1) AS avg_recency_days,
        ROUND(AVG(frequency_orders), 2) AS avg_orders,
        ROUND(AVG(avg_review_score), 2) AS avg_review_score,
        ROUND(100.0 * SUM(CASE WHEN late_delivery_orders > 0 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 2) AS pct_with_late_delivery
    FROM analytics.vw_customer_rfm_segments
    GROUP BY customer_segment
)
SELECT
    customer_segment,
    customer_count,
    ROUND(100.0 * customer_count / NULLIF(SUM(customer_count) OVER (), 0), 2) AS pct_of_customers,
    total_revenue,
    ROUND(100.0 * total_revenue / NULLIF(SUM(total_revenue) OVER (), 0), 2) AS pct_of_revenue,
    avg_ltv,
    avg_recency_days,
    avg_orders,
    avg_review_score,
    pct_with_late_delivery
FROM segment_agg
ORDER BY total_revenue DESC;
