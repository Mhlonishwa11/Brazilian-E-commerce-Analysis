--First i create the database for the ecommerce
create database Brazilian_Ecommerce;

--Create schemas so there no collision of names and for neatness
create schema raw_ecommerce;
create schema staging_ecommerce;
create schema analytical_ecommerce;

--Create a raw tables for convience so i make sure everything is in
create table raw_ecommerce.customers(
	customer_id text,
	customer_unique_id text,
	customer_zip_code_prefix text,
	customer_city text,
	customer_state text
	
);

create table raw_ecommerce.geolocation(
	geolocation_zip_code_prefix text,
	geolocation_latitude text,
	geolocation_longitude text,
	geolocation_city text,
	geolocation_state text
);

create table raw_ecommerce.order_items(
	order_id text,
	order_item_id text,
	product_id text,
	seller_id text,
	shipping_limit_date text,
	price text,
	freight_value text
);

create table raw_ecommerce.order_payments(
	order_id text,
	payment_sequential text,
	payment_type text,
	payment_installments text,
	payment_value text
);

create table raw_ecommerce.order_reviews(
	review_id text,
	order_id text,
	review_score text,
	review_comment_title text,
	review_comment_message text,
	review_creation_date text,
	review_answer_timestamp text
);

create table raw_ecommerce.orders(
	order_id text,
	customer_id text,
	order_purchase_timestamp text,
	order_status text,
	order_approved_at text,
	order_delivered_carrier_date text,
	order_delivered_customer_date text,
	order_estimate_delivery_time text
);

--Renamed the column because I made a mistake
alter table raw_ecommerce.orders
rename column order_estimate_delivery_time to order_estimated_delivery_date;

create table raw_ecommerce.products(
	product_id text,
	product_category_name text,
	product_name_length text,
	product_description_length text,
	product_photos_qty text,
	product_weight_g text,
	product_length_cm text,
	product_height_cm text,
	product_width_cm text
);

CREATE TABLE raw_ecommerce.sellers (
    seller_id text,
    seller_zip_code_prefix text,
    seller_city text,
    seller_state text
);

create table raw_ecommerce.product_category_name_translation(
	product_category_name text,
	product_category_name_english text
);

select*from raw_ecommerce.orders;

--I am confirming row counts and spot-checking a couple of tables
SELECT 'customers' AS table_name, COUNT(*) FROM raw_ecommerce.customers
UNION ALL SELECT 'geolocation', COUNT(*) FROM raw_ecommerce.geolocation
UNION ALL SELECT 'orders', COUNT(*) FROM raw_ecommerce.orders
UNION ALL SELECT 'order_items', COUNT(*) FROM raw_ecommerce.order_items
UNION ALL SELECT 'order_payments', COUNT(*) FROM raw_ecommerce.order_payments
UNION ALL SELECT 'order_reviews', COUNT(*) FROM raw_ecommerce.order_reviews
UNION ALL SELECT 'products', COUNT(*) FROM raw_ecommerce.products
UNION ALL SELECT 'sellers', COUNT(*) FROM raw_ecommerce.sellers
UNION ALL SELECT 'category_translation', COUNT(*) FROM raw_ecommerce.product_category_name_translation;


--Everything looks good and now i am making a staging table
--I'm keeping other columns as TEXT to avoid brittle imports...
--to validate lengths with queries later.
CREATE TABLE staging_ecommerce.customers (
    customer_id TEXT,
    customer_unique_id TEXT,
    customer_zip_code_prefix TEXT,
    customer_city TEXT,
    customer_state TEXT
);

CREATE TABLE staging_ecommerce.sellers (
    seller_id TEXT,
    seller_zip_code_prefix TEXT,
    seller_city TEXT,
    seller_state TEXT
);

CREATE TABLE staging_ecommerce.product_name_category_translation (
    product_category_name TEXT,
    product_category_name_english TEXT
);

CREATE TABLE staging_ecommerce.geolocation (
    geolocation_zip_code_prefix TEXT,
    geolocation_latitude DOUBLE PRECISION,
    geolocation_longitude DOUBLE PRECISION,
    geolocation_city TEXT,
    geolocation_state TEXT
);

CREATE TABLE staging_ecommerce.products (
    product_id TEXT,
    product_category_name TEXT,
    product_name_length INTEGER,
    product_description_length INTEGER,
    product_photos_qty INTEGER,
    product_weight_g NUMERIC(12,2),
    product_length_cm NUMERIC(12,2),
    product_height_cm NUMERIC(12,2),
    product_width_cm NUMERIC(12,2)
);

CREATE TABLE staging_ecommerce.orders (
    order_id TEXT,
    customer_id TEXT,
    order_status TEXT,
    order_purchase_timestamp TIMESTAMP,
    order_approved_at TIMESTAMP,
    order_delivered_carrier_date TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP
);

CREATE TABLE staging_ecommerce.order_items (
    order_id TEXT,
    order_item_id INTEGER,
    product_id TEXT,
    seller_id TEXT,
    shipping_limit_date TIMESTAMP,
    price NUMERIC(12,2),
    freight_value NUMERIC(12,2)
);

CREATE TABLE staging_ecommerce.order_payments (
    order_id TEXT,
    payment_sequential INTEGER,
    payment_type TEXT,
    payment_installments INTEGER,
    payment_value NUMERIC(12,2)
);

CREATE TABLE staging_ecommerce.order_reviews (
    review_id TEXT,
    order_id TEXT,
    review_score INTEGER,
    review_comment_title TEXT,
    review_comment_message TEXT,
    review_creation_date TIMESTAMP,
    review_answer_timestamp TIMESTAMP
);

select*from staging_ecommerce.order_items;

--Now I'll insert the data into the rows
insert into staging_ecommerce.order_payments
select	
	trim(order_id),
	nullif(trim(payment_sequential), '')::integer,
	lower(trim(payment_type)),
	nullif(trim(payment_installments), '')::integer,
	nullif(trim(payment_value), '')::numeric(12,2)
FROM raw_ecommerce.order_payments;	

insert into staging_ecommerce.customers
select distinct
	trim(customer_id),
	trim(customer_unique_id),
	trim(customer_zip_code_prefix),
	Upper(trim(customer_city)),
	Upper(trim(customer_state))
from raw_ecommerce.customers;	

--MODE() WITHIN GROUP (ORDER BY ...) is an ordered-set aggregate that 
--returns the most frequent value within each GROUP BY bucket (zip_code_prefix).
insert into staging_ecommerce.geolocation
select distinct
	trim(geolocation_zip_code_prefix),
	avg(nullif(trim(geolocation_latitude), ''):: DOUBLE PRECISION) AS latitide,
	avg(nullif(trim(geolocation_longitude), ''):: DOUBLE PRECISION) AS longitude,
	mode() within group (order by lower(trim(geolocation_city))) as city,
	mode() within group (order by lower(trim(geolocation_state))) as state_name
FROM raw_ecommerce.geolocation
GROUP BY trim(geolocation_zip_code_prefix);

insert into staging_ecommerce.order_items
select
	trim(order_id),
	nullif(trim(order_item_id), ''):: integer,
	trim(product_id),
	trim(seller_id),
	nullif(trim(shipping_limit_date), ''):: timestamp,
	nullif(trim(price), ''):: numeric(12,2),
	nullif(trim(freight_value), ''):: numeric(12,2)
from raw_ecommerce.order_items;

INSERT INTO staging_ecommerce.orders
SELECT
    TRIM(order_id),
    TRIM(customer_id),
    LOWER(TRIM(order_status)),
    NULLIF(TRIM(order_purchase_timestamp), '')::TIMESTAMP,
    NULLIF(TRIM(order_approved_at), '')::TIMESTAMP,
    NULLIF(TRIM(order_delivered_carrier_date), '')::TIMESTAMP,
    NULLIF(TRIM(order_delivered_customer_date), '')::TIMESTAMP,
    NULLIF(TRIM(order_estimated_delivery_date), '')::TIMESTAMP
FROM raw_ecommerce.orders;
	
insert into staging_ecommerce.order_reviews
select distinct on (trim(review_id))
	trim(review_id),
	trim(order_id),
	nullif(trim(review_score), ''):: integer,
	trim(review_comment_title),
	trim(review_comment_message),
	nullif(trim(review_creation_date), ''):: TIMESTAMP,
	nullif(trim(review_answer_timestamp), ''):: timestamp
FROM raw_ecommerce.order_reviews
order by
trim(review_id),
nullif(trim(review_answer_timestamp), ''):: timestamp desc nulls last;
	
insert into staging_ecommerce.products
select
	trim(product_id),
	trim(product_category_name),
	nullif(trim(product_name_length), ''):: integer,
	nullif(trim(product_description_length), ''):: integer,
	nullif(trim(product_photos_qty), ''):: integer,
	nullif(trim(product_weight_g), ''):: numeric(12,2),
	nullif(trim(product_length_cm), ''):: numeric(12,2),
	nullif(trim(product_height_cm), ''):: numeric(12,2),
	nullif(trim(product_width_cm), ''):: numeric(12,2)
from raw_ecommerce.products;	


insert into staging_ecommerce.product_name_category_translation(
	product_category_name,
	product_category_name_english
	)
select
	nullif(trim(product_category_name), ''),
	nullif(trim(product_category_name_english), '')
from raw_ecommerce.product_category_name_translation;	


insert into staging_ecommerce.sellers(
	seller_id,
	seller_zip_code_prefix,
	seller_city,
	seller_state
)	
select
	trim(seller_id),
	trim(seller_zip_code_prefix),
	lower(trim(seller_city)),
	lower(trim(seller_state))
from raw_ecommerce.sellers;	


--Create or replace  view tells the database to save this query as a virtual table. everytime i query it
--it recalculates on the fly from staging
CREATE OR REPLACE VIEW analytical_ecommerce.fct_orders AS

--joining orders from staging_ecommerce.order_items, an order gets duplicated for every item it contains
--I used a CTE(with)  to group and sum those  tables down to one row per order before touvhinh the main orders table
WITH payments_agg AS (
    SELECT
        order_id,
        SUM(payment_value) AS total_payment_value,
        COUNT(*) AS payment_installment_rows
    FROM staging_ecommerce.order_payments
    GROUP BY order_id
),
items_agg AS (
    SELECT
        order_id,
        COUNT(*) AS item_count,
        SUM(price) AS items_subtotal,
        SUM(freight_value) AS freight_total
    FROM staging_ecommerce.order_items
    GROUP BY order_id
)
SELECT
    o.order_id,
    o.customer_id,
    o.order_status,
    o.order_purchase_timestamp,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
	
--subtracting order_purchase_timestamp from order_delivered_customer_date givesthe exact duration
--and dividingby 86400 turns the seconds into calendar days(86400 is the seconds a day)
    EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0
        AS delivery_days,
    (o.order_delivered_customer_date::date > o.order_estimated_delivery_date::date)
        AS is_late_delivery, 
--making sure the input 0 if the are empty with coalesce		
    COALESCE(i.item_count, 0) AS item_count,
    COALESCE(i.items_subtotal, 0) AS items_subtotal,
    COALESCE(i.freight_total, 0) AS freight_total,
    COALESCE(p.total_payment_value, 0) AS total_payment_value,
    r.review_score
FROM staging_ecommerce.orders o
--Join the tables so everything makes sense, because without join the data cannot help me come up with decisions
LEFT JOIN items_agg i ON i.order_id = o.order_id
LEFT JOIN payments_agg p ON p.order_id = o.order_id
LEFT JOIN staging_ecommerce.order_reviews r ON r.order_id = o.order_id;

-- Maps customer IDs to unique cities and states by deduplicating geolocation rows
CREATE OR Replace view analytical_ecommerce.dim_customers as 
with dedup_geo as(
select
	geolocation_zip_code_prefix,
	min(geolocation_city) as geolocation_city,
	min(geolocation_state) as geolocation_state
from staging_ecommerce.geolocation	
group by geolocation_zip_code_prefix
)

select
	customers.customer_id,
	customers.customer_unique_id,
	customers.customer_zip_code_prefix,
	dedup_geo.geolocation_city,
	dedup_geo.geolocation_state
from staging_ecommerce.customers
left join dedup_geo
on dedup_geo.geolocation_zip_code_prefix = customers.customer_zip_code_prefix;

-- enriches products with English category names from the translation lookup table
CREATE OR REPLACE VIEW analytical_ecommerce.dim_products as
SELECT
	product_id,
	coalesce(t.product_category_name_english, p.product_category_name, 'Unknown') as product_category,
	product_name_length,
	product_description_length,
	product_photos_qty,
	product_weight_g,
	product_length_cm,
	product_height_cm,
	product_width_cm

from staging_ecommerce.products p
left join staging_ecommerce.product_name_category_translation as t
on p.product_category_name = t.product_category_name;


-- Grain: one row per seller_id
-- Deduplicates geolocation by zip prefix before attaching city and state to sellers
CREATE OR REPLACE VIEW analytical_ecommerce.dim_sellers AS
WITH dedup_geo AS (
    -- Pick one city/state per zip prefix to prevent row duplication on join
    SELECT
        geolocation_zip_code_prefix,
        MIN(geolocation_city) AS geolocation_city,
        MIN(geolocation_state) AS geolocation_state
    FROM staging_ecommerce.geolocation
    GROUP BY geolocation_zip_code_prefix
)
SELECT
    s.seller_id,
    s.seller_zip_code_prefix,
    g.geolocation_city,
    g.geolocation_state
FROM staging_ecommerce.sellers AS s
-- Left join keeps all sellers even if their zip prefix isn't in geolocation
LEFT JOIN dedup_geo AS g
    ON g.geolocation_zip_code_prefix = s.seller_zip_code_prefix;


--fct_orders, dim_customers, dim_products, and dim_sellers.
--They separate business activity from the descriptive details
--The fact table holds the measurable business events—every order, the revenue, and when it shipped
--The dimension tables hold the descriptive context—who the customer is, what the product is, and who the seller is
--Separating them keeps the database lean, prevents duplicate data, and gives Power BI a clean, predictable...
--...structure for my reporting.


-- checking if total rows match distinct primary key counts
SELECT 'fct_orders' AS view_name, COUNT(*) AS total_rows, COUNT(DISTINCT order_id) AS unique_ids
FROM analytical_ecommerce.fct_orders
UNION ALL
SELECT 'dim_customers', COUNT(*), COUNT(DISTINCT customer_id)
FROM analytical_ecommerce.dim_customers
UNION ALL
SELECT 'dim_products', COUNT(*), COUNT(DISTINCT product_id)
FROM analytical_ecommerce.dim_products
UNION ALL
SELECT 'dim_sellers', COUNT(*), COUNT(DISTINCT seller_id)
FROM analytical_ecommerce.dim_sellers;

-- Check 1: confirming if staging customers already has duplicate customer_id rows
SELECT
    customer_id,
    COUNT(*) AS row_count
FROM staging_ecommerce.customers
GROUP BY customer_id
HAVING COUNT(*) > 1
ORDER BY row_count DESC;

-- Check 2: seeing which orders multiply in fct_orders
SELECT
    order_id,
    COUNT(*) AS row_count
FROM analytical_ecommerce.fct_orders 
GROUP BY order_id
HAVING COUNT(*) > 1
ORDER BY row_count DESC;
	
-- Grain: one row per customer_id
-- Deduplicates both staging customers and geolocation before joining
CREATE OR REPLACE VIEW analytical_ecommerce.dim_customers AS
WITH dedup_customers AS (
    -- Collapsing duplicate staging customer rows to one per customer_id
    SELECT DISTINCT ON (customer_id)
        customer_id,
        customer_unique_id,
        customer_zip_code_prefix
    FROM staging_ecommerce.customers
    ORDER BY customer_id
),
dedup_geo AS (
    -- choosing one city/state per zip prefix to prevent join fan-out
    SELECT
        geolocation_zip_code_prefix,
        MIN(geolocation_city) AS geolocation_city,
        MIN(geolocation_state) AS geolocation_state
    FROM staging_ecommerce.geolocation
    GROUP BY geolocation_zip_code_prefix
)
SELECT
    c.customer_id,
    c.customer_unique_id,
    c.customer_zip_code_prefix,
    g.geolocation_city,
    g.geolocation_state
FROM dedup_customers AS c
-- Left join keeps all customers even if zip prefix is missing from geolocation
LEFT JOIN dedup_geo AS g
    ON g.geolocation_zip_code_prefix = c.customer_zip_code_prefix;


-- I want to pinpoint which joined table has multiple rows for a single order_id
SELECT 'orders' AS src, COUNT(*) FROM staging_ecommerce.orders WHERE order_id = '03c939fd7fd3b38f8485a0f95798f1f6'
UNION ALL
SELECT 'order_payments', COUNT(*) FROM staging_ecommerce.order_payments WHERE order_id = '03c939fd7fd3b38f8485a0f95798f1f6'
UNION ALL
SELECT 'order_reviews', COUNT(*) FROM staging_ecommerce.order_reviews WHERE order_id = '03c939fd7fd3b38f8485a0f95798f1f6'
UNION ALL
SELECT 'order_items', COUNT(*) FROM staging_ecommerce.order_items WHERE order_id = '03c939fd7fd3b38f8485a0f95798f1f6';



-- Pre-aggregates order_reviews to avoid fan-out when joining to orders
CREATE OR REPLACE VIEW analytical_ecommerce.fct_orders AS
WITH reviews_agg AS (
    -- Collapsing multiple reviews per order into a single row
    SELECT
        order_id,
        AVG(review_score) AS avg_review_score,
        COUNT(*) AS review_count
    FROM staging_ecommerce.order_reviews
    GROUP BY order_id
)
SELECT
    o.*,
    r.avg_review_score,
    r.review_count
FROM staging_ecommerce.orders AS o
LEFT JOIN reviews_agg AS r
    ON o.order_id = r.order_id;

-- Drop first when changing column structure, then recreate at order grain
DROP VIEW IF EXISTS analytical_ecommerce.fct_orders;

CREATE VIEW analytical_ecommerce.fct_orders AS
WITH reviews_agg AS (
    -- Collapse multiple reviews per order to prevent join fan-out
    SELECT
        order_id,
        AVG(review_score) AS avg_review_score,
        COUNT(*) AS review_count
    FROM staging_ecommerce.order_reviews
    GROUP BY order_id
)
SELECT
    o.*,
    r.avg_review_score,
    r.review_count
FROM staging_ecommerce.orders AS o
LEFT JOIN reviews_agg AS r
    ON o.order_id = r.order_id;	

SELECT 'fct_orders' AS view_name, COUNT(*) AS total_rows, COUNT(DISTINCT order_id) AS unique_keys
FROM analytical_ecommerce.fct_orders
UNION ALL
SELECT 'dim_customers', COUNT(*), COUNT(DISTINCT customer_id)
FROM analytical_ecommerce.dim_customers
UNION ALL
SELECT 'dim_products', COUNT(*), COUNT(DISTINCT product_id)
FROM analytical_ecommerce.dim_products
UNION ALL
SELECT 'dim_sellers', COUNT(*), COUNT(DISTINCT seller_id)
FROM analytical_ecommerce.dim_sellers;	

--now there are no duplicates
