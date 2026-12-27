/*
===============================================================================
DDL Script: Create Gold Views
===============================================================================
Script purpose:
    This script creates the gold layer as views on top of the silver tables.
    The gold layer is a galaxy schema: four facts that share dim_product and
    dim_warehouse, plus three dimensions that each belong to one fact.
    Dimensions describe the business (products, warehouses, suppliers,
    carriers, customer cities) and facts record what happened (customer
    orders, daily stock, purchase orders and stock movements). Power BI
    reads its data from these views.

What it creates:
    Dimensions
        gold.dim_product                one row per product
        gold.dim_warehouse              one row per warehouse
        gold.dim_supplier               one row per supplier
        gold.dim_carrier                one row per transport company
        gold.dim_region                 one row per customer delivery city
    Facts
        gold.fact_order_lines           one row per customer order line
        gold.fact_inventory_daily       one row per product, warehouse and day
        gold.fact_purchase_order_lines  one row per purchase order line
        gold.fact_stock_movements       one row per stock movement

How it is built:
    Each dimension gets a surrogate key (<name>_key) numbered with ROW_NUMBER.
    Each fact looks up those keys by joining to the dimensions, so the facts
    hold keys in place of the source codes.
    The dimensions are created first because the facts join to them.
    The facts also carry calculated columns such as delay days, on-time and
    in-full flags, sales values and stock values, so every report uses the
    same business rules.
    The date table is built in Power BI, so there is no date dimension here.
    Views hold no data of their own. They always show the current silver
    data, so the gold layer needs no load procedure.

Usage:
    Run after silver.load_silver has finished.
    The script can be run again at any time. CREATE OR ALTER replaces each
    view in place.
===============================================================================
*/


-- Work in the project database
USE supply_chain_dwh;
GO


-- =============================================================================
-- Dimension: gold.dim_product
-- One row per product, with its category, main supplier, prices and stock rules
-- =============================================================================
CREATE OR ALTER VIEW gold.dim_product AS
SELECT 
	ROW_NUMBER() OVER(ORDER BY P.product_id) AS product_key,  -- Surrogate key that the facts join on
	P.product_id,
	P.product_name,
	P.category,
	P.sub_category,
	P.primary_supplier_id,
	S.supplier_name AS primary_supplier_name,  -- Supplier name copied in so reports can show it without linking two dimensions
	P.unit_cost AS cost_price,
	P.unit_price AS list_price,
	P.holding_cost_rate AS annual_holding_cost_rate,
	P.reorder_point,
	P.safety_stock,
	P.standard_lead_time_days
FROM silver.sc_products AS P
LEFT JOIN silver.sc_suppliers AS S  -- LEFT JOIN keeps every product, even one without a matching supplier
	ON P.primary_supplier_id = S.supplier_id;
GO


-- =============================================================================
-- Dimension: gold.dim_warehouse
-- One row per warehouse, with its location and storage capacity
-- =============================================================================
CREATE OR ALTER VIEW gold.dim_warehouse AS
SELECT
	ROW_NUMBER() OVER(ORDER BY warehouse_id) AS warehouse_key,  -- Surrogate key that the facts join on
	warehouse_id,
	warehouse_name,
	region AS warehouse_region,    -- warehouse_ prefix keeps these apart from customer locations in reports
	state AS warehouse_state,
	city AS warehouse_city,
	capacity_units
FROM silver.sc_warehouses;
GO


-- =============================================================================
-- Dimension: gold.dim_supplier
-- One row per supplier, with its location and order contact email
-- =============================================================================
CREATE OR ALTER VIEW gold.dim_supplier AS
SELECT 
	ROW_NUMBER() OVER(ORDER BY supplier_id) AS supplier_key,  -- Surrogate key that the facts join on
	supplier_id,
	supplier_name,
	state AS supplier_state,   -- supplier_ prefix keeps these apart from customer and warehouse locations
	city AS supplier_city,
	contact_email
FROM silver.sc_suppliers;
GO


-- =============================================================================
-- Dimension: gold.dim_carrier
-- One row per transport company, with its transport mode and on-time target
-- =============================================================================
CREATE OR ALTER VIEW gold.dim_carrier AS
SELECT 
	ROW_NUMBER() OVER(ORDER BY carrier_id) AS carrier_key,    -- Surrogate key that the facts join on
	carrier_id,
	carrier_name,
	transport_mode,
	sla_on_time_target AS on_time_target    -- Share of deliveries the carrier promised to make on time
FROM silver.sc_carriers;
GO



-- =============================================================================
-- Dimension: gold.dim_region
-- One row per customer delivery city, with its state and sales region
-- Built from the order lines, since the source has no separate city table
-- =============================================================================
CREATE OR ALTER VIEW gold.dim_region AS
SELECT 
	ROW_NUMBER() OVER(ORDER BY customer_city) AS region_key,   -- Surrogate key that the facts join on
	customer_city,
	region AS customer_region,
	customer_state
FROM silver.sc_customer_orders
GROUP BY customer_city,    -- GROUP BY leaves one row per city before the key is numbered
	customer_state, 
	region;
GO



-- =============================================================================
-- Fact: gold.fact_order_lines
-- One row per product in one customer order (order_id + order_line_no)
-- =============================================================================
CREATE OR ALTER VIEW gold.fact_order_lines AS
SELECT 
	S.order_id,
	S.order_line_no,
	P.product_key,
	W.warehouse_key,
	C.carrier_key,
	R.region_key,
	-- Blank customer code shown as UNKNOWN so reports show a clear label
	CASE
		WHEN S.customer_id IS NULL THEN 'UNKNOWN'
		ELSE S.customer_id
	END AS customer_id,
	S.order_date,
	S.promised_date AS promised_delivery_date,
	S.ship_date,
	S.delivered_date,
	S.ordered_qty,
	S.delivered_qty,
	S.unit_price,
	S.discount AS discount_rate,
	S.freight_cost,
	-- Days against the promised date: positive is late, negative is early
	DATEDIFF(DAY, S.promised_date, S.delivered_date) AS delivery_delay_days,
	-- 1 when delivered on or before the promised date, 0 when late, empty when not delivered
	CASE
		WHEN S.delivered_date IS NULL THEN NULL
		WHEN S.delivered_date <= S.promised_date THEN 1
		ELSE 0
	END AS on_time_flag,
	-- 1 when every ordered unit was delivered, 0 when short or cancelled, empty while in transit
	CASE
		WHEN S.delivered_qty IS NULL THEN NULL
		WHEN S.delivered_qty = S.ordered_qty THEN 1
		ELSE 0
	END AS in_full_flag,
	-- 1 only when the line was both on time and in full, empty while in transit
	CASE
		WHEN S.delivered_qty IS NULL THEN NULL
		WHEN S.delivered_date <= S.promised_date AND S.delivered_qty = S.ordered_qty THEN 1
		ELSE 0
	END AS otif_flag,
	-- What the customer paid for the delivered units, after discount
	S.delivered_qty * S.unit_price * (1 - S.discount) AS net_sales,
	-- Value of the ordered units that were never delivered
	(S.ordered_qty - S.delivered_qty) * S.unit_price * (1 - S.discount) AS lost_sales,
	S.order_status
FROM silver.sc_customer_orders AS S
-- Look up the surrogate keys; LEFT JOIN keeps every order line even if a code finds no match
LEFT JOIN gold.dim_product AS P
	ON S.product_id = P.product_id
LEFT JOIN gold.dim_warehouse AS W
	ON S.warehouse_id = W.warehouse_id
LEFT JOIN gold.dim_carrier AS C
	ON S.carrier_id = C.carrier_id
LEFT JOIN gold.dim_region AS R
	ON S.customer_city = R.customer_city;
GO



-- =============================================================================
-- Fact: gold.fact_inventory_daily
-- One row per product, per warehouse, per day: the closing stock of that day
-- Stock figures are closing balances, so they are never added across days
-- =============================================================================
CREATE OR ALTER VIEW gold.fact_inventory_daily AS
SELECT 
	S.snapshot_date AS stock_date,
	W.warehouse_key,
	P.product_key,
	S.on_hand_qty,
	-- 1 when the product has no stock at that warehouse on that day
	CASE
		WHEN S.on_hand_qty = 0 THEN 1
		ELSE 0
	END AS stockout_flag,
	-- Money held in stock, valued at purchase cost
	S.on_hand_qty * P.cost_price AS stock_value_at_cost,
	-- Cost of keeping that stock for one day (yearly rate divided by 365)
	S.on_hand_qty * P.cost_price * P.annual_holding_cost_rate / 365 AS daily_holding_cost
FROM silver.sc_stock_levels AS S
-- Look up the surrogate keys; dim_product also supplies the cost price and holding cost rate
LEFT JOIN gold.dim_warehouse AS W
	ON S.warehouse_id = W.warehouse_id
LEFT JOIN gold.dim_product AS P
	ON S.product_id = P.product_id;
GO



-- =============================================================================
-- Fact: gold.fact_purchase_order_lines
-- One row per product in one purchase order (po_id + po_line_no)
-- Includes open and cancelled lines; supplier results cover received lines only
-- =============================================================================
CREATE OR ALTER VIEW gold.fact_purchase_order_lines AS
SELECT 
	S.po_id,
	S.po_line_no,
	SU.supplier_key,
	W.warehouse_key,
	P.product_key,
	S.po_date,
	S.promised_date AS promised_delivery_date,
	S.received_date,
	S.ordered_qty,
	S.received_qty,
	S.rejected_qty,
	S.unit_cost,
	-- Days against the promised date: positive is late, negative is early
	DATEDIFF(DAY, S.promised_date, S.received_date) AS supplier_delay_days,
	-- Days from raising the PO to receiving the goods
	DATEDIFF(DAY, S.po_date, S.received_date) AS actual_lead_time_days,
	-- 1 when received on or before the promised date, 0 when late, empty when not received
	CASE
		WHEN S.received_date IS NULL THEN NULL
		WHEN S.received_date <= S.promised_date THEN 1
		ELSE 0
	END AS supplier_on_time_flag,
	-- 1 when the good units (received minus rejected) match the order, 0 when short, empty when not received
	CASE
		WHEN S.received_qty IS NULL THEN NULL
		WHEN S.received_qty - S.rejected_qty = S.ordered_qty THEN 1
		ELSE 0
	END AS supplier_in_full_flag,
	S.po_status
FROM silver.sc_supplier_deliveries AS S
-- Look up the surrogate keys; LEFT JOIN keeps every PO line even if a code finds no match
LEFT JOIN gold.dim_supplier AS SU
	ON S.supplier_id = SU.supplier_id
LEFT JOIN gold.dim_warehouse AS W
	ON S.warehouse_id = W.warehouse_id
LEFT JOIN gold.dim_product AS P
	ON S.product_id = P.product_id;
GO



-- =============================================================================
-- Fact: gold.fact_stock_movements
-- One row per stock movement: goods in, goods out, or a stock adjustment
-- Receipts and dispatches repeat events already in the purchase and order facts,
-- so their totals are never added together with those facts
-- =============================================================================
CREATE OR ALTER VIEW gold.fact_stock_movements AS
SELECT 
	S.movement_id,
	W.warehouse_key,
	P.product_key,
	S.movement_timestamp AS movement_datetime,
	-- Date part only, so the movement can link to the Power BI date table
	CAST(S.movement_timestamp AS DATE) AS movement_date,
	S.movement_type,
	-- Splits adjustments into their two causes, read from the source document prefix
	CASE
		WHEN LEFT(S.reference_id, 3) = 'DMG' THEN 'DAMAGE'
		WHEN LEFT(S.reference_id, 3) = 'CC-' THEN 'COUNT CORRECTION'
		ELSE NULL
	END AS adjustment_reason,
	S.reference_id AS source_document,
	S.quantity AS movement_qty,
	-- Value of the movement at purchase cost: positive when stock goes up, negative when it goes down
	S.quantity * P.cost_price AS movement_value_at_cost
FROM silver.sc_stock_movements AS S
-- Look up the surrogate keys; dim_product also supplies the cost price
LEFT JOIN gold.dim_warehouse AS W
	ON S.warehouse_id = W.warehouse_id
LEFT JOIN gold.dim_product AS P
	ON S.product_id = P.product_id;
GO



