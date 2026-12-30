-- ============================================================================
-- Load Olist CSV files into PostgreSQL raw.* tables (Docker / container path)
-- ============================================================================
-- Run inside the Docker PostgreSQL container:
--   docker exec -i olist_postgres psql -U olist_user -d olist_retention -f /sql/02_load_data.sql
--
-- If running via host psql instead, use scripts/load_olist.py or replace
-- '/data/raw/' with 'data/raw/' and COPY with \copy.
-- ============================================================================

TRUNCATE TABLE
    raw.order_reviews,
    raw.order_payments,
    raw.order_items,
    raw.orders,
    raw.customers,
    raw.products,
    raw.sellers,
    raw.geolocation,
    raw.product_category_name_translation
CASCADE;

COPY raw.customers FROM '/data/raw/olist_customers_dataset.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.orders FROM '/data/raw/olist_orders_dataset.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.products FROM '/data/raw/olist_products_dataset.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.sellers FROM '/data/raw/olist_sellers_dataset.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.order_items FROM '/data/raw/olist_order_items_dataset.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.order_payments FROM '/data/raw/olist_order_payments_dataset.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.order_reviews FROM '/data/raw/olist_order_reviews_dataset.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.geolocation FROM '/data/raw/olist_geolocation_dataset.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
COPY raw.product_category_name_translation FROM '/data/raw/product_category_name_translation.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

-- Quick row-count verification
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM raw.customers
UNION ALL SELECT 'orders', COUNT(*) FROM raw.orders
UNION ALL SELECT 'products', COUNT(*) FROM raw.products
UNION ALL SELECT 'sellers', COUNT(*) FROM raw.sellers
UNION ALL SELECT 'order_items', COUNT(*) FROM raw.order_items
UNION ALL SELECT 'order_payments', COUNT(*) FROM raw.order_payments
UNION ALL SELECT 'order_reviews', COUNT(*) FROM raw.order_reviews
UNION ALL SELECT 'geolocation', COUNT(*) FROM raw.geolocation
UNION ALL SELECT 'category_translation', COUNT(*) FROM raw.product_category_name_translation
ORDER BY table_name;
