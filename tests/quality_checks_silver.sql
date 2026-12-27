/*
===============================================================================
Quality Checks: Silver Layer
===============================================================================
Script purpose:
    This script checks the silver tables after silver.load_silver has run. It
    proves that every fix made during cleaning worked, and that the tables
    agree with each other before the data moves on to the gold layer.

How the script is organised:
    Part 1: Checks after the load, one table at a time
        Each table gets its own section, in this order:
            carriers, customer_orders, products, supplier_deliveries,
            suppliers, stock_levels, stock_movements, warehouses
        These checks confirm that duplicates are gone, values use one
        format and spelling, conversions left no empty values, and dates
        fall inside the business period.

    Part 2: Checks between tables
        Links to products, suppliers, carriers and warehouses: every key
            in a child table exists in its parent table
        Stock movement references: every dispatch and receipt points to a
            real order line or PO line
        Matching values: prices, costs, quantities and dates agree between
            related tables
        Business rules: warehouse regions match customer regions, and stock
            never goes above warehouse capacity
        Stock balance: yesterday's stock plus today's movements equals
            today's stock, for every product, warehouse and day

How to read the results:
    Every query has an expectation line just above it.
    "Expectation: No Results" means the query should return no rows. Any row
    it does return is a problem to fix.
    Other queries return a short list or a count to review, and their
    expectation line says what a clean result looks like.

Usage:
    Run after silver.load_silver has finished.
    Run each query on its own and compare the result with its expectation.
    This script only reads data and changes nothing.
===============================================================================
*/

-- Work in the project database
USE supply_chain_dwh;
GO

-- ===============================================================
-- PART 1: Checks after the load, one table at a time
-- ===============================================================

-- ---------------------------------------------------------------
-- silver.sc_carriers
-- ---------------------------------------------------------------

-- Check that transport modes use one spelling and SLA targets are decimals between 0 and 1
-- Expectation: No Results
SELECT *
FROM silver.sc_carriers
WHERE transport_mode NOT IN ('Road', 'Air', 'Rail')
	OR sla_on_time_target IS NULL
	OR sla_on_time_target <= 0
	OR sla_on_time_target >= 1;


-- ---------------------------------------------------------------
-- silver.sc_customer_orders
-- ---------------------------------------------------------------

-- Find dates that failed to convert (only Cancelled lines may lack a ship date, and only Cancelled and In Transit lines may lack a delivered date)
-- Expectation: No Results
SELECT 
	order_id, 
	order_line_no, 
	order_status, 
	order_date, 
	promised_date, 
	ship_date, 
	delivered_date
FROM silver.sc_customer_orders
WHERE order_date IS NULL
	OR promised_date IS NULL
	OR (ship_date IS NULL AND order_status <> 'CANCELLED')
	OR (delivered_date IS NULL AND order_status NOT IN ('CANCELLED', 'IN TRANSIT'));


-- Find order dates outside the business period
-- Expectation: No Results
SELECT 
	order_id, 
	order_line_no, 
	order_date
FROM silver.sc_customer_orders
WHERE order_date < '2024-01-01'
	OR order_date > '2025-12-31';


-- ---------------------------------------------------------------
-- silver.sc_products
-- ---------------------------------------------------------------

-- Compare total rows with unique products to confirm duplicates are gone
-- Expectation: Both numbers are the same
SELECT
	COUNT(*) AS total_rows,
	COUNT(DISTINCT product_id) AS unique_products
FROM silver.sc_products;


-- Find product names that still have end spaces or double spaces
-- Expectation: No Results
SELECT 
	product_id, 
	product_name
FROM silver.sc_products
WHERE product_name LIKE '%  %'
   OR DATALENGTH(product_name) != DATALENGTH(TRIM(product_name));


-- Count categories and sub-categories to confirm case variants are merged
-- Expectation: 5 categories, as in the business brief, and no sub-category counted twice in different case
SELECT
	COUNT(DISTINCT category) AS categories,
	COUNT(DISTINCT sub_category) AS sub_categories
FROM silver.sc_products;


-- Find empty values in the number columns, including the filled unit_cost
-- Expectation: No Results
SELECT *
FROM silver.sc_products
WHERE unit_cost IS NULL OR unit_price IS NULL OR reorder_point IS NULL
   OR safety_stock IS NULL OR standard_lead_time_days IS NULL OR holding_cost_rate IS NULL;


-- Check that the price is above the cost and safety stock is not above the reorder point
-- Expectation: No Results
SELECT *
FROM silver.sc_products
WHERE unit_price <= unit_cost
   OR safety_stock > reorder_point;



-- ---------------------------------------------------------------
-- silver.sc_supplier_deliveries
-- ---------------------------------------------------------------

-- Find duplicate PO lines to confirm the copies were removed
-- Expectation: No Results
SELECT 
	po_id, 
	po_line_no, 
	COUNT(*) AS row_count
FROM silver.sc_supplier_deliveries
GROUP BY po_id, po_line_no
HAVING COUNT(*) > 1;


-- List supplier_id values to confirm one format
-- Expectation: Every value in the SUP + 3 digits format
SELECT 
	supplier_id, 
	COUNT(*) AS row_count
FROM silver.sc_supplier_deliveries
GROUP BY supplier_id
ORDER BY supplier_id;


-- List po_status values to confirm one spelling per status
-- Expectation: Only RECEIVED, PARTIALLY RECEIVED, OPEN and CANCELLED
SELECT 
	po_status, 
	COUNT(*) AS row_count
FROM silver.sc_supplier_deliveries
GROUP BY po_status;


-- Find empty values in columns that must always be filled
-- Expectation: No Results
SELECT 
	po_id, 
	po_line_no, 
	po_date, 
	promised_date, 
	ordered_qty, 
	unit_cost
FROM silver.sc_supplier_deliveries
WHERE po_line_no IS NULL
	OR po_date IS NULL
	OR promised_date IS NULL
	OR ordered_qty IS NULL
	OR unit_cost IS NULL;


-- Check that received lines have a received date, received quantity and rejected quantity
-- Expectation: No Results
SELECT 
	po_id, 
	po_line_no, 
	po_status, 
	received_date, 
	received_qty, 
	rejected_qty
FROM silver.sc_supplier_deliveries
WHERE po_status IN ('RECEIVED', 'PARTIALLY RECEIVED')
	AND (received_date IS NULL OR received_qty IS NULL OR rejected_qty IS NULL);


-- Check that promised and received dates are not before the PO date
-- Expectation: No Results
SELECT 
	po_id, 
	po_line_no, 
	po_date, 
	promised_date, 
	received_date
FROM silver.sc_supplier_deliveries
WHERE promised_date < po_date
	OR received_date < po_date;


-- Find PO dates outside the business period
-- Expectation: No Results
SELECT 
	po_id, 
	po_line_no, 
	po_date
FROM silver.sc_supplier_deliveries
WHERE po_date < '2024-01-01'
	OR po_date > '2025-12-31';


-- Check that every line of a PO has the same supplier, warehouse and PO date
-- Expectation: No Results
SELECT 
	po_id,
	COUNT(DISTINCT supplier_id) AS supplier_count,
	COUNT(DISTINCT warehouse_id) AS warehouse_count,
	COUNT(DISTINCT po_date) AS po_date_count
FROM silver.sc_supplier_deliveries
GROUP BY po_id
HAVING COUNT(DISTINCT supplier_id) > 1
	OR COUNT(DISTINCT warehouse_id) > 1
	OR COUNT(DISTINCT po_date) > 1;


-- ---------------------------------------------------------------
-- silver.sc_suppliers
-- ---------------------------------------------------------------

-- Find duplicate supplier_id values to confirm the copies were removed
-- Expectation: No Results
SELECT 
	supplier_id, 
	COUNT(*) AS row_count
FROM silver.sc_suppliers
GROUP BY supplier_id
HAVING COUNT(*) > 1;


-- Find phones that are not exactly 10 digits
-- Expectation: No Results
SELECT 
	supplier_id, 
	phone
FROM silver.sc_suppliers
WHERE LEN(phone) <> 10
	OR phone LIKE '%[^0-9]%';


-- Find the old city name to confirm it was changed
-- Expectation: No Results
SELECT 
	supplier_id, 
	city
FROM silver.sc_suppliers
WHERE city = 'MYSORE';


-- ---------------------------------------------------------------
-- silver.sc_stock_levels
-- ---------------------------------------------------------------

-- Find duplicate rows for the same day, warehouse and product
-- Expectation: No Results
SELECT 
	snapshot_date, 
	warehouse_id, 
	product_id, 
	COUNT(*) AS row_count
FROM silver.sc_stock_levels
GROUP BY snapshot_date, 
	warehouse_id, 
	product_id
HAVING COUNT(*) > 1;


-- Find days where a warehouse does not have every product
-- Expectation: No Results
SELECT 
	snapshot_date, 
	warehouse_id, 
	COUNT(DISTINCT product_id) AS product_count
FROM silver.sc_stock_levels
GROUP BY snapshot_date, 
	warehouse_id
HAVING COUNT(DISTINCT product_id) <> 300;


-- Find product_id values not in the P + 4 digits format
-- Expectation: No Results
SELECT 
	product_id, 
	COUNT(*) AS row_count
FROM silver.sc_stock_levels
WHERE product_id NOT LIKE 'P[0-9][0-9][0-9][0-9]'
GROUP BY product_id;


-- Find negative stock counts
-- Expectation: No Results
SELECT *
FROM silver.sc_stock_levels
WHERE on_hand_qty < 0;


-- Find empty values in any column
-- Expectation: No Results
SELECT *
FROM silver.sc_stock_levels
WHERE snapshot_date IS NULL
	OR warehouse_id IS NULL
	OR product_id IS NULL
	OR on_hand_qty IS NULL;


-- Count rows and days per warehouse to confirm no day is missing
-- Expectation: Every warehouse has the same row count and a row for every day of the period
SELECT 
	warehouse_id,
	COUNT(*) AS row_count,
	COUNT(DISTINCT snapshot_date) AS total_days
FROM silver.sc_stock_levels
GROUP BY warehouse_id;



-- ---------------------------------------------------------------
-- silver.sc_stock_movements
-- ---------------------------------------------------------------

-- Find empty values in any column, including timestamps that failed to convert
-- Expectation: No Results
SELECT *
FROM silver.sc_stock_movements
WHERE movement_id IS NULL
	OR movement_timestamp IS NULL
	OR movement_type IS NULL
	OR warehouse_id IS NULL
	OR product_id IS NULL
	OR quantity IS NULL
	OR reference_id IS NULL;


-- List movement types to confirm short forms were changed to full words
-- Expectation: Only RECEIPT, DISPATCH and ADJUSTMENT
SELECT 
	movement_type, 
	COUNT(*) AS row_count
FROM silver.sc_stock_movements
GROUP BY movement_type;


-- Find movements outside the business period (the upper limit includes the whole last day)
-- Expectation: No Results
SELECT 
	movement_id, 
	movement_timestamp
FROM silver.sc_stock_movements
WHERE movement_timestamp < '2024-01-01'
	OR movement_timestamp >= '2026-01-01';



-- ---------------------------------------------------------------
-- silver.sc_warehouses
-- ---------------------------------------------------------------

-- Find empty values in any column, including capacities that failed to convert
-- Expectation: No Results
SELECT *
FROM silver.sc_warehouses
WHERE warehouse_id IS NULL
	OR warehouse_name IS NULL
	OR city IS NULL
	OR state IS NULL
	OR region IS NULL
	OR capacity_units IS NULL;


-- Find the old city name to confirm it was changed
-- Expectation: No Results
SELECT 
	warehouse_id, 
	city
FROM silver.sc_warehouses
WHERE city = 'GURGAON';



-- ===============================================================
-- PART 2: Checks between tables
-- ===============================================================

-- ---------------------------------------------------------------
-- Links to silver.sc_products
-- ---------------------------------------------------------------

-- Check that every product on an order line exists in products
-- Expectation: No Results
SELECT 
	order_id, 
	order_line_no, 
	product_id
FROM silver.sc_customer_orders
WHERE product_id NOT IN (
	SELECT product_id 
	FROM silver.sc_products);


-- Check that every product on a PO line exists in products
-- Expectation: No Results
SELECT 
	po_id, 
	po_line_no, 
	product_id
FROM silver.sc_supplier_deliveries
WHERE product_id NOT IN (
	SELECT product_id 
	FROM silver.sc_products);

-- Check that every product in the daily stock exists in products
-- Expectation: No Results
SELECT DISTINCT 
	product_id
FROM silver.sc_stock_levels
WHERE product_id NOT IN (
	SELECT product_id 
	FROM silver.sc_products);

-- Check that every product in the stock movements exists in products
-- Expectation: No Results
SELECT 
	movement_id, 
	product_id
FROM silver.sc_stock_movements
WHERE product_id NOT IN (
	SELECT product_id 
	FROM silver.sc_products);


-- ---------------------------------------------------------------
-- Links to silver.sc_suppliers
-- ---------------------------------------------------------------

-- Check that every supplier on a PO line exists in suppliers
-- Expectation: No Results
SELECT 
	po_id, 
	po_line_no, 
	supplier_id
FROM silver.sc_supplier_deliveries
WHERE supplier_id NOT IN (
	SELECT supplier_id 
	FROM silver.sc_suppliers);

-- Check that every product's main supplier exists in suppliers
-- Expectation: No Results
SELECT 
	product_id, 
	primary_supplier_id
FROM silver.sc_products
WHERE primary_supplier_id NOT IN (
	SELECT supplier_id 
	FROM silver.sc_suppliers);


-- ---------------------------------------------------------------
-- Link to silver.sc_carriers
-- ---------------------------------------------------------------

-- Check that every carrier on an order line exists in carriers
-- Expectation: No Results
SELECT 
	order_id, 
	order_line_no, 
	carrier_id
FROM silver.sc_customer_orders
WHERE carrier_id NOT IN (
	SELECT carrier_id 
	FROM silver.sc_carriers);


-- ---------------------------------------------------------------
-- Links to silver.sc_warehouses
-- ---------------------------------------------------------------

-- Check that every warehouse on an order line exists in warehouses
-- Expectation: No Results
SELECT 
	order_id, 
	order_line_no, 
	warehouse_id
FROM silver.sc_customer_orders
WHERE warehouse_id NOT IN (
	SELECT warehouse_id 
	FROM silver.sc_warehouses);

-- Check that every warehouse on a PO line exists in warehouses
-- Expectation: No Results
SELECT 
	po_id, 
	po_line_no, 
	warehouse_id
FROM silver.sc_supplier_deliveries
WHERE warehouse_id NOT IN (
	SELECT warehouse_id 
	FROM silver.sc_warehouses);

-- Check that every warehouse in the daily stock exists in warehouses
-- Expectation: No Results
SELECT DISTINCT 
	warehouse_id
FROM silver.sc_stock_levels
WHERE warehouse_id NOT IN (
	SELECT warehouse_id 
	FROM silver.sc_warehouses);

-- Check that every warehouse in the stock movements exists in warehouses
-- Expectation: No Results
SELECT 
	movement_id, 
	warehouse_id
FROM silver.sc_stock_movements
WHERE warehouse_id NOT IN (
	SELECT warehouse_id 
	FROM silver.sc_warehouses);


-- ---------------------------------------------------------------
-- Stock movement references
-- (reference_id holds the source document code, rebuilt here from the parent columns)
-- ---------------------------------------------------------------

-- Check that every dispatch points to a real order line (order_id + '-' + order_line_no)
-- Expectation: No Results
SELECT 
	movement_id, 
	reference_id
FROM silver.sc_stock_movements
WHERE LEFT(reference_id, 3) = 'SO-'
	AND reference_id NOT IN (
		SELECT CONCAT(order_id, '-', order_line_no)
		FROM silver.sc_customer_orders);

-- Check that every receipt points to a real PO line (po_id + '-' + po_line_no)
-- Expectation: No Results
SELECT 
	movement_id,
	reference_id
FROM silver.sc_stock_movements
WHERE LEFT(reference_id, 3) = 'PO-'
	AND reference_id NOT IN (
		SELECT CONCAT(po_id, '-', po_line_no)
		FROM silver.sc_supplier_deliveries);



-- ---------------------------------------------------------------
-- Matching values between tables
-- ---------------------------------------------------------------

-- Check that the price on each order line matches the product list price
-- Expectation: No Results
SELECT
	o.order_id,
	o.order_line_no,
	o.product_id,
	o.unit_price AS order_price,
	p.unit_price AS list_price
FROM silver.sc_customer_orders AS o
JOIN silver.sc_products AS p
	ON o.product_id = p.product_id
WHERE o.unit_price <> p.unit_price;

-- Check that the cost on each PO line matches the product cost
-- Expectation: No Results
SELECT 
	d.po_id,
	d.po_line_no,
	d.product_id,
	d.unit_cost AS po_unit_cost,
	p.unit_cost AS product_unit_cost
FROM silver.sc_supplier_deliveries AS d
JOIN silver.sc_products AS p
	ON d.product_id = p.product_id
WHERE d.unit_cost <> p.unit_cost;

-- Check that each receipt adds the received quantity minus the rejected quantity of its PO line
-- Expectation: No Results
SELECT 
	movement.movement_id,
	movement.reference_id,
	movement.quantity,
	po_line.received_qty,
	po_line.rejected_qty
FROM silver.sc_stock_movements AS movement
JOIN silver.sc_supplier_deliveries AS po_line
	ON movement.reference_id = CONCAT(po_line.po_id, '-', po_line.po_line_no)
WHERE movement.movement_type = 'RECEIPT'
	AND movement.quantity <> po_line.received_qty - po_line.rejected_qty;

-- Check that each receipt happens on the received date of its PO line
-- Expectation: No Results
SELECT 
	movement.movement_id,
	movement.reference_id,
	movement.movement_timestamp,
	po_line.received_date
FROM silver.sc_stock_movements AS movement
JOIN silver.sc_supplier_deliveries AS po_line
	ON movement.reference_id = CONCAT(po_line.po_id, '-', po_line.po_line_no)
WHERE movement.movement_type = 'RECEIPT'
	AND CAST(movement.movement_timestamp AS DATE) <> po_line.received_date;

-- Check that each dispatch matches its order line (delivered quantity for delivered lines, never above the ordered quantity for lines in transit)
-- Expectation: No Results
SELECT 
	movement.movement_id,
	movement.reference_id,
	order_line.order_status,
	-movement.quantity AS dispatched_qty,
	order_line.ordered_qty,
	order_line.delivered_qty
FROM silver.sc_stock_movements AS movement
JOIN silver.sc_customer_orders AS order_line
	ON movement.reference_id = CONCAT(order_line.order_id, '-', order_line.order_line_no)
WHERE movement.movement_type = 'DISPATCH'
	AND ((order_line.order_status IN ('DELIVERED', 'PARTIALLY DELIVERED') AND -movement.quantity <> order_line.delivered_qty)
		OR (order_line.order_status = 'IN TRANSIT' AND -movement.quantity > order_line.ordered_qty));

-- Check that each dispatch happens on the ship date of its order line
-- Expectation: No Results
SELECT 
	movement.movement_id,
	movement.reference_id,
	movement.movement_timestamp,
	order_line.ship_date
FROM silver.sc_stock_movements AS movement
JOIN silver.sc_customer_orders AS order_line
	ON movement.reference_id = CONCAT(order_line.order_id, '-', order_line.order_line_no)
WHERE movement.movement_type = 'DISPATCH'
	AND CAST(movement.movement_timestamp AS DATE) <> order_line.ship_date;



-- ---------------------------------------------------------------
-- Business rules across tables
-- ---------------------------------------------------------------

-- Check that every warehouse region is also used in customer_orders, so one region list serves both tables
-- Expectation: No Results
SELECT DISTINCT 
	region
FROM silver.sc_warehouses
WHERE region NOT IN (
	SELECT region 
	FROM silver.sc_customer_orders);

-- Check that the total stock in a warehouse never goes above its capacity on any day
-- Expectation: No Results
SELECT 
	stock.snapshot_date,
	stock.warehouse_id,
	SUM(stock.on_hand_qty) AS total_stock,
	warehouse.capacity_units
FROM silver.sc_stock_levels AS stock
JOIN silver.sc_warehouses AS warehouse
	ON stock.warehouse_id = warehouse.warehouse_id
GROUP BY stock.snapshot_date, stock.warehouse_id, warehouse.capacity_units
HAVING SUM(stock.on_hand_qty) > warehouse.capacity_units;



-- ---------------------------------------------------------------
-- Stock balance: stock_levels against stock_movements
-- Yesterday's closing stock + today's net movements = today's closing stock.
-- Checked for every product at every warehouse on every day, including the rebuilt days.
-- ---------------------------------------------------------------

-- Net stock change for each product, warehouse and day
WITH daily_net_movement AS (
	SELECT 
		warehouse_id,
		product_id,
		CAST(movement_timestamp AS DATE) AS movement_date,
		SUM(quantity) AS net_qty
	FROM silver.sc_stock_movements
	GROUP BY warehouse_id, product_id, CAST(movement_timestamp AS DATE)
)
-- Find days where the stock does not balance (a day with no movements counts as 0)
-- Expectation: No Results
SELECT 
	today.snapshot_date,
	today.warehouse_id,
	today.product_id,
	yesterday.on_hand_qty AS yesterday_qty,
	CASE WHEN movement.net_qty IS NULL THEN 0 ELSE movement.net_qty END AS net_qty,
	today.on_hand_qty AS today_qty
FROM silver.sc_stock_levels AS today
JOIN silver.sc_stock_levels AS yesterday
	ON yesterday.warehouse_id = today.warehouse_id
	AND yesterday.product_id = today.product_id
	AND yesterday.snapshot_date = DATEADD(DAY, -1, today.snapshot_date)
LEFT JOIN daily_net_movement AS movement
	ON movement.warehouse_id = today.warehouse_id
	AND movement.product_id = today.product_id
	AND movement.movement_date = today.snapshot_date
WHERE yesterday.on_hand_qty + CASE WHEN movement.net_qty IS NULL THEN 0 ELSE movement.net_qty END <> today.on_hand_qty;