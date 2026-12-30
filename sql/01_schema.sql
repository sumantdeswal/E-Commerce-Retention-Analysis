-- ============================================================================
-- Olist Brazilian E-Commerce Dataset - PostgreSQL Raw Schema
-- ============================================================================
-- Notes on Olist data quirks:
-- 1. Zip code prefixes are stored as VARCHAR(10) to preserve leading zeros.
-- 2. review_id in olist_order_reviews_dataset is NOT globally unique across
--    orders, so no primary key is enforced on review_id alone.
-- 3. Some product_category_name values are absent from the translation CSV;
--    no strict FK is enforced from products to category_translation.
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS raw;
CREATE SCHEMA IF NOT EXISTS analytics;

DROP TABLE IF EXISTS raw.order_reviews CASCADE;
DROP TABLE IF EXISTS raw.order_payments CASCADE;
DROP TABLE IF EXISTS raw.order_items CASCADE;
DROP TABLE IF EXISTS raw.orders CASCADE;
DROP TABLE IF EXISTS raw.customers CASCADE;
DROP TABLE IF EXISTS raw.products CASCADE;
DROP TABLE IF EXISTS raw.sellers CASCADE;
DROP TABLE IF EXISTS raw.geolocation CASCADE;
DROP TABLE IF EXISTS raw.product_category_name_translation CASCADE;

CREATE TABLE raw.customers (
    customer_id              VARCHAR(32) PRIMARY KEY,
    customer_unique_id       VARCHAR(32) NOT NULL,
    customer_zip_code_prefix VARCHAR(10),
    customer_city            TEXT,
    customer_state           CHAR(2)
);

CREATE TABLE raw.orders (
    order_id                      VARCHAR(32) PRIMARY KEY,
    customer_id                   VARCHAR(32) NOT NULL REFERENCES raw.customers(customer_id),
    order_status                  VARCHAR(32) NOT NULL,
    order_purchase_timestamp      TIMESTAMP   NOT NULL,
    order_approved_at             TIMESTAMP,
    order_delivered_carrier_date  TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP
);

CREATE TABLE raw.products (
    product_id                 VARCHAR(32) PRIMARY KEY,
    product_category_name      TEXT,
    product_name_lenght        INTEGER,
    product_description_lenght INTEGER,
    product_photos_qty         INTEGER,
    product_weight_g           NUMERIC(12, 2),
    product_length_cm          NUMERIC(10, 2),
    product_height_cm          NUMERIC(10, 2),
    product_width_cm           NUMERIC(10, 2)
);

CREATE TABLE raw.sellers (
    seller_id              VARCHAR(32) PRIMARY KEY,
    seller_zip_code_prefix VARCHAR(10),
    seller_city            TEXT,
    seller_state           CHAR(2)
);

CREATE TABLE raw.order_items (
    order_id            VARCHAR(32)    NOT NULL REFERENCES raw.orders(order_id),
    order_item_id       INTEGER        NOT NULL,
    product_id          VARCHAR(32)    NOT NULL REFERENCES raw.products(product_id),
    seller_id           VARCHAR(32)    NOT NULL REFERENCES raw.sellers(seller_id),
    shipping_limit_date TIMESTAMP      NOT NULL,
    price               NUMERIC(12, 2) NOT NULL,
    freight_value       NUMERIC(12, 2) NOT NULL,
    PRIMARY KEY (order_id, order_item_id)
);

CREATE TABLE raw.order_payments (
    order_id             VARCHAR(32)    NOT NULL REFERENCES raw.orders(order_id),
    payment_sequential   INTEGER        NOT NULL,
    payment_type         VARCHAR(32)    NOT NULL,
    payment_installments INTEGER        NOT NULL,
    payment_value        NUMERIC(12, 2) NOT NULL,
    PRIMARY KEY (order_id, payment_sequential)
);

CREATE TABLE raw.order_reviews (
    review_id               VARCHAR(32) NOT NULL,
    order_id                VARCHAR(32) NOT NULL REFERENCES raw.orders(order_id),
    review_score            INTEGER     NOT NULL,
    review_comment_title    TEXT,
    review_comment_message  TEXT,
    review_creation_date    TIMESTAMP,
    review_answer_timestamp TIMESTAMP
);

CREATE TABLE raw.geolocation (
    geolocation_zip_code_prefix VARCHAR(10)      NOT NULL,
    geolocation_lat             DOUBLE PRECISION NOT NULL,
    geolocation_lng             DOUBLE PRECISION NOT NULL,
    geolocation_city            TEXT,
    geolocation_state           CHAR(2)
);

CREATE TABLE raw.product_category_name_translation (
    product_category_name         TEXT PRIMARY KEY,
    product_category_name_english TEXT NOT NULL
);

-- Indexes to speed up retention & segmentation joins and window functions
CREATE INDEX idx_customers_unique_id     ON raw.customers (customer_unique_id);
CREATE INDEX idx_orders_customer_id      ON raw.orders (customer_id);
CREATE INDEX idx_orders_purchase_ts      ON raw.orders (order_purchase_timestamp);
CREATE INDEX idx_orders_status           ON raw.orders (order_status);
CREATE INDEX idx_order_items_product_id  ON raw.order_items (product_id);
CREATE INDEX idx_order_reviews_order_id  ON raw.order_reviews (order_id);
CREATE INDEX idx_geolocation_zip_prefix  ON raw.geolocation (geolocation_zip_code_prefix);
