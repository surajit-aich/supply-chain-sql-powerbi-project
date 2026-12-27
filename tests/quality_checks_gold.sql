/*
===============================================================================
Quality Checks: Gold Layer
===============================================================================
Script purpose:
    This script checks the gold views after they are created. It proves that
    the star schema joins correctly, so Power BI gets one clean row for every
    record in silver and every fact row links to its dimensions.

How the script is organised:
    Group 1: Dimensions, one row per business code
        Each product, warehouse, supplier, carrier and customer city appears
        once. A repeated row would give one code two keys and double the
        fact rows linked to it.
    Group 2: Facts, every row finds its dimensions
        No fact row has an empty key, so nothing drops out of a report when
        it is filtered by a dimension.
    Group 3: Facts, same row count as their silver source
        Each fact has exactly as many rows as its silver table, so no join
        repeated or lost a row.

How to read the results:
    Every query has an expectation line just above it.
    "Expectation: No Results" means the query should return no rows. Any row
    it does return is a problem to fix.
    The row count queries return two numbers side by side, and the two
    should be equal.

Usage:
    Run after ddl_gold.sql has created the views.
    This script only reads data and changes nothing.
===============================================================================
*/

-- Work in the project database
USE supply_chain_dwh;
GO

-- ---------------------------------------------------------------
-- Dimensions: one row per business code
-- ---------------------------------------------------------------

-- Check that each product appears once in dim_product
-- Expectation: No Results
SELECT 
	product_id,
	COUNT(*) AS row_count
FROM gold.dim_product
GROUP BY product_id
HAVING COUNT(*) > 1;


-- Check that each warehouse appears once in dim_warehouse
-- Expectation: No Results
SELECT 
	warehouse_id,
	COUNT(*) AS row_count
FROM gold.dim_warehouse
GROUP BY warehouse_id
HAVING COUNT(*) > 1;


-- Check that each supplier appears once in dim_supplier
-- Expectation: No Results
SELECT 
	supplier_id,
	COUNT(*) AS row_count
FROM gold.dim_supplier
GROUP BY supplier_id
HAVING COUNT(*) > 1;


-- Check that each carrier appears once in dim_carrier
-- Expectation: No Results
SELECT 
	carrier_id,
	COUNT(*) AS row_count
FROM gold.dim_carrier
GROUP BY carrier_id
HAVING COUNT(*) > 1;


-- Check that each customer city appears once in dim_region
-- Expectation: No Results
SELECT 
	customer_city,
	COUNT(*) AS row_count
FROM gold.dim_region
GROUP BY customer_city
HAVING COUNT(*) > 1;


-- ---------------------------------------------------------------
-- Facts: every row finds its dimensions
-- ---------------------------------------------------------------

-- Check that every order line has a product, warehouse, carrier and region key
-- Expectation: No Results
SELECT 
	order_id,
	order_line_no
FROM gold.fact_order_lines
WHERE product_key IS NULL
	OR warehouse_key IS NULL
	OR carrier_key IS NULL
	OR region_key IS NULL;


-- Check that every daily stock row has a warehouse and product key
-- Expectation: No Results
SELECT 
	stock_date,
	warehouse_key,
	product_key
FROM gold.fact_inventory_daily
WHERE warehouse_key IS NULL
	OR product_key IS NULL;


-- Check that every PO line has a supplier, warehouse and product key
-- Expectation: No Results
SELECT 
	po_id,
	po_line_no
FROM gold.fact_purchase_order_lines
WHERE supplier_key IS NULL
	OR warehouse_key IS NULL
	OR product_key IS NULL;


-- Check that every stock movement has a warehouse and product key
-- Expectation: No Results
SELECT 
	movement_id
FROM gold.fact_stock_movements
WHERE warehouse_key IS NULL
	OR product_key IS NULL;


-- ---------------------------------------------------------------
-- Facts: same row count as their silver source
-- ---------------------------------------------------------------

-- Check that fact_order_lines has one row per silver order line
-- Expectation: gold_rows equals silver_rows
SELECT 
	(SELECT COUNT(*) FROM gold.fact_order_lines) AS gold_rows,
	(SELECT COUNT(*) FROM silver.sc_customer_orders) AS silver_rows;


-- Check that fact_inventory_daily has one row per silver stock row
-- Expectation: gold_rows equals silver_rows
SELECT 
	(SELECT COUNT(*) FROM gold.fact_inventory_daily) AS gold_rows,
	(SELECT COUNT(*) FROM silver.sc_stock_levels) AS silver_rows;


-- Check that fact_purchase_order_lines has one row per silver PO line
-- Expectation: gold_rows equals silver_rows
SELECT 
	(SELECT COUNT(*) FROM gold.fact_purchase_order_lines) AS gold_rows,
	(SELECT COUNT(*) FROM silver.sc_supplier_deliveries) AS silver_rows;


-- Check that fact_stock_movements has one row per silver movement
-- Expectation: gold_rows equals silver_rows
SELECT 
	(SELECT COUNT(*) FROM gold.fact_stock_movements) AS gold_rows,
	(SELECT COUNT(*) FROM silver.sc_stock_movements) AS silver_rows;










