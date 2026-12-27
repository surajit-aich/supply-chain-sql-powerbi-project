/*
===============================================================================
Stored Procedure: silver.load_silver
===============================================================================
Script purpose:
    This procedure loads the silver schema from the bronze schema. It reads the
    raw text in each bronze table, cleans and standardises it, converts every
    column to its proper data type, and inserts the result into the matching
    silver table.

    Each table is a full load: the silver table is emptied first and then
    loaded again, so the procedure can be run any number of times.

    The cleaning rules come from the bronze quality checks in
    quality_checks_bronze.sql.

Load order:
    Sales tables        carriers, customer_orders
    Purchasing tables   products, supplier_deliveries, suppliers
    Warehouse tables    stock_levels, stock_movements, then a step that
                        rebuilds missing days of stock from the movements,
                        then warehouses

What it reports:
    For each table: rows loaded, the bronze row count, rows removed during
    cleaning, and the load time in milliseconds. A warning is printed when a
    table loads no rows, and the total load time is printed at the end.
    If any step fails, the error details are printed and the error is raised
    again so the run is marked as failed.

Parameters:
    None.

Usage:
    Run after bronze.load_bronze has finished.
    EXEC silver.load_silver;
===============================================================================
*/

-- Work in the project database
USE supply_chain_dwh;
GO

-- Create the procedure, or replace it if it already exists
CREATE OR ALTER PROCEDURE silver.load_silver 
AS
BEGIN

	-- Variables for the load time of each table, the whole run, and the row counts
	DECLARE @start_time DATETIME2;
	DECLARE @end_time DATETIME2;
	DECLARE @batch_start DATETIME2;
	DECLARE @batch_end DATETIME2;
	DECLARE @row_count INT;
	DECLARE @bronze_count INT;
	

	BEGIN TRY

		-- Start the timer for the whole load
		SET @batch_start = SYSDATETIME();

		PRINT '================================================';
		PRINT 'Loading Silver Layer';
		PRINT '================================================';

		-- ======================================================
		-- Sales tables
		-- ======================================================
		PRINT '--------------------------------------------------------';
		PRINT 'Loading Sales Tables';
		PRINT '--------------------------------------------------------';
		
		
		
		-- ------------------------------------------------------
		-- silver.sc_carriers
		-- ------------------------------------------------------
		SET @start_time = SYSDATETIME();
		-- Full load: empty the table first so a rerun never doubles the rows
		PRINT '>> Truncating table: silver.sc_carriers';
		TRUNCATE TABLE silver.sc_carriers;
		-- Clean each column and insert the result into the silver table
		PRINT '>> Inserting data into: silver.sc_carriers';
		INSERT INTO silver.sc_carriers (
			carrier_id,
			carrier_name,
			transport_mode,
			sla_on_time_target
		)
		SELECT 
			carrier_id,
			carrier_name,
			-- One spelling per transport mode
			CASE 
				WHEN UPPER(TRIM(transport_mode)) = 'ROAD' THEN 'Road'
				WHEN UPPER(TRIM(transport_mode)) = 'AIR' THEN 'Air'
				WHEN UPPER(TRIM(transport_mode)) = 'RAIL' THEN 'Rail'
				ELSE TRIM(transport_mode)
			END AS transport_mode,
			-- Turn percent values like 95% into decimals like 0.95
			CASE
				WHEN RIGHT(TRIM(sla_on_time_target),1) = '%'
					THEN TRY_CAST(REPLACE(TRIM(sla_on_time_target),'%','') AS DECIMAL(10,4)) / 100
				ELSE TRY_CAST(TRIM(sla_on_time_target) AS DECIMAL(10,4))
			END AS sla_on_time_target
		FROM bronze.sc_carriers;
		-- Read the row count straight after the insert, before the next statement resets it
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		-- Bronze row count, to show how many rows cleaning removed
		SELECT @bronze_count = COUNT(*) FROM bronze.sc_carriers;
		-- Warn when nothing was loaded
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into silver.sc_carriers';
		-- Report rows removed during cleaning
		IF @row_count < @bronze_count
			PRINT '>> NOTE: ' + CAST(@bronze_count - @row_count AS NVARCHAR) + ' rows removed during cleaning';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR) + ' (Bronze rows: ' + CAST(@bronze_count AS NVARCHAR) + ')';
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';


		-- ------------------------------------------------------
		-- silver.sc_customer_orders
		-- ------------------------------------------------------
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating table: silver.sc_customer_orders';
		TRUNCATE TABLE silver.sc_customer_orders;
		
		PRINT '>> Inserting data into: silver.sc_customer_orders';
		-- Number the copies of each order line so only the first copy is kept
		WITH numbered_order_lines AS (
		SELECT 
			order_id,
			order_line_no,
			order_date,
			customer_id,
			customer_city,
			customer_state,
			region,
			warehouse_id,
			product_id,
			ordered_qty,
			unit_price,
			discount,
			promised_date,
			ship_date,
			delivered_date,
			delivered_qty,
			carrier_id,
			freight_cost,
			order_status,
			ROW_NUMBER() OVER(PARTITION BY order_id, order_line_no
				ORDER BY order_id) AS copy_no
		FROM bronze.sc_customer_orders
		)
		INSERT INTO silver.sc_customer_orders (
			order_id,
			order_line_no,
			order_date,
			customer_id,
			customer_city,
			customer_state,
			region,
			warehouse_id,
			product_id,
			ordered_qty,
			unit_price,
			discount,
			promised_date,
			ship_date,
			delivered_date,
			delivered_qty,
			carrier_id,
			freight_cost,
			order_status
		)
		SELECT 
			order_id,
			TRY_CAST(order_line_no AS INT) AS order_line_no,
			-- Read slash dates as day first (style 103), other formats directly
			CASE
				WHEN order_date LIKE '%/%' THEN TRY_CONVERT(DATE, order_date, 103)
				ELSE TRY_CAST(order_date AS DATE)
			END AS order_date,
			customer_id,
			-- Change old and short city names to current names, all in capitals
			CASE 
				WHEN UPPER(TRIM(customer_city)) IN ('BANGALORE', 'BLR') THEN 'BENGALURU'
				WHEN UPPER(TRIM(customer_city)) = 'BARODA' THEN 'VADODARA'
				WHEN UPPER(TRIM(customer_city)) = 'COCHIN' THEN 'KOCHI'
				WHEN UPPER(TRIM(customer_city)) = 'GURGAON' THEN 'GURUGRAM'
				WHEN UPPER(TRIM(customer_city)) = 'HUBLI' THEN 'HUBBALLI'
				WHEN UPPER(TRIM(customer_city)) = 'MANGALORE' THEN 'MANGALURU'
				WHEN UPPER(TRIM(customer_city)) = 'MYSORE' THEN 'MYSURU'
				WHEN UPPER(TRIM(customer_city)) = 'PONDICHERRY' THEN 'PUDUCHERRY'
				WHEN UPPER(TRIM(customer_city)) = 'TRIVANDRUM' THEN 'THIRUVANANTHAPURAM'
				WHEN UPPER(TRIM(customer_city)) = 'VIZAG' THEN 'VISAKHAPATNAM'
				ELSE UPPER(TRIM(customer_city))
			END AS customer_city,
			UPPER(TRIM(customer_state)) AS customer_state,
			UPPER(TRIM(region)) AS region,
			warehouse_id,
			product_id,
			-- Fix ordered quantities typed with an extra zero on delivered lines
			CASE
				WHEN UPPER(TRIM(order_status)) IN ('DELIVERED', 'DLVD') AND 
					TRY_CAST(TRIM(ordered_qty) AS INT) = 10 * TRY_CAST(delivered_qty AS INT)
						THEN TRY_CAST(delivered_qty AS INT)
				ELSE TRY_CAST(ordered_qty AS INT)
			END AS ordered_qty,
			-- Remove the Rs. text before converting to a number
			TRY_CAST(TRIM(REPLACE(unit_price, 'Rs.', '')) AS DECIMAL(10,2)) AS unit_price,
			-- Turn percent values into decimals
			CASE
				WHEN RIGHT(TRIM(discount), 1) = '%'
					THEN TRY_CAST(REPLACE(TRIM(discount), '%', '') AS DECIMAL(10,4)) / 100
				ELSE TRY_CAST(TRIM(discount) AS DECIMAL(10,4))
			END AS discount,
			CASE
				WHEN promised_date LIKE '%/%' THEN TRY_CONVERT(DATE, promised_date, 103)
				ELSE TRY_CAST(promised_date AS DATE)
			END AS promised_date,
			CASE
				WHEN ship_date LIKE '%/%' THEN TRY_CONVERT(DATE, ship_date, 103)
				ELSE TRY_CAST(ship_date AS DATE)
			END AS ship_date,
			CASE
				WHEN delivered_date LIKE '%/%' THEN TRY_CONVERT(DATE, delivered_date, 103)
				ELSE TRY_CAST(delivered_date AS DATE)
			END AS delivered_date,
			TRY_CAST(delivered_qty AS INT) AS delivered_qty,
			-- Change carrier names to their carrier codes
			CASE 
				WHEN TRIM(carrier_id) = 'Swiftline Logistics' THEN 'CR01'
				WHEN TRIM(carrier_id) = 'Garuda Air Cargo' THEN 'CR02'
				WHEN TRIM(carrier_id) = 'Rail Setu Freight' THEN 'CR03'
				WHEN TRIM(carrier_id) = 'Metro Dash Couriers' THEN 'CR04'
				WHEN TRIM(carrier_id) = 'Highway King Transport' THEN 'CR05'
				ELSE carrier_id
			END AS carrier_id,
			TRY_CAST(freight_cost AS DECIMAL(10,2)) AS freight_cost,
			-- One spelling per status, with short forms changed to full words
			CASE 
				WHEN UPPER(TRIM(order_status)) = 'DLVD' THEN 'DELIVERED'
				WHEN UPPER(TRIM(order_status)) IN ('PART DELIVERED', 'PARTIAL') THEN 'PARTIALLY DELIVERED'
				WHEN UPPER(TRIM(order_status)) IN ('CANCELED', 'CNCL') THEN 'CANCELLED'
				WHEN UPPER(TRIM(order_status)) = 'IN-TRANSIT' THEN 'IN TRANSIT'
				ELSE UPPER(TRIM(order_status))
			END AS order_status
		FROM numbered_order_lines
		WHERE copy_no = 1;  -- keep one copy of each order line
		-- Row count, duration and warnings, as in carriers
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		SELECT @bronze_count = COUNT(*) FROM bronze.sc_customer_orders;
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into silver.sc_customer_orders';
		IF @row_count < @bronze_count
			PRINT '>> NOTE: ' + CAST(@bronze_count - @row_count AS NVARCHAR) + ' rows removed during cleaning';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR) + ' (Bronze rows: ' + CAST(@bronze_count AS NVARCHAR) + ')';
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';

		
		
		-- ======================================================
		-- Purchasing tables
		-- ======================================================
		PRINT '--------------------------------------------------------';
		PRINT 'Loading Purchasing Tables';
		PRINT '--------------------------------------------------------';
		
		-- ------------------------------------------------------
		-- silver.sc_products
		-- ------------------------------------------------------
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating table: silver.sc_products';
		TRUNCATE TABLE silver.sc_products;

		PRINT '>> Inserting data into: silver.sc_products';
		-- Number the copies of each product so only the first copy is kept
		WITH numbered_products AS (
		SELECT 
			product_id,
			product_name,
			category,
			sub_category,
			unit_cost,
			unit_price,
			reorder_point,
			safety_stock,
			standard_lead_time_days,
			primary_supplier_id,
			holding_cost_rate,
			ROW_NUMBER() OVER(PARTITION BY product_id
				ORDER BY product_id) AS copy_no
		FROM bronze.sc_products
		)
		-- Purchase cost of each product from its purchase orders, used to fill a missing cost
		,po_cost_per_product AS (
		SELECT DISTINCT
			product_id,
			unit_cost AS po_unit_cost
		FROM bronze.sc_supplier_deliveries
		)
		INSERT INTO silver.sc_products (
			product_id,
			product_name,
			category,
			sub_category,
			unit_cost,
			unit_price,
			reorder_point,
			safety_stock,
			standard_lead_time_days,
			primary_supplier_id,
			holding_cost_rate
		)
		SELECT 
			P.product_id,
			-- Remove end spaces and double spaces
			REPLACE(TRIM(P.product_name),'  ',' ') AS product_name,
			UPPER(TRIM(P.category)) AS category,
			UPPER(TRIM(P.sub_category)) AS sub_category,
			-- Fill a missing cost with the product's purchase order cost
			CASE
				WHEN P.unit_cost IS NULL THEN TRY_CAST(C.po_unit_cost AS DECIMAL(10,2))
				ELSE TRY_CAST(P.unit_cost AS DECIMAL(10,2))
			END AS unit_cost,
			-- Remove the Rs. text before converting to a number
			TRY_CAST(TRIM(REPLACE(P.unit_price, 'Rs.', '')) AS DECIMAL(10,2)) AS unit_price,
			TRY_CAST(P.reorder_point AS INT) AS reorder_point,
			TRY_CAST(P.safety_stock AS INT) AS safety_stock,
			TRY_CAST(P.standard_lead_time_days AS INT) AS standard_lead_time_days,
			P.primary_supplier_id,
			TRY_CAST(P.holding_cost_rate AS DECIMAL(5,4)) AS holding_cost_rate
		FROM numbered_products AS P
		LEFT JOIN po_cost_per_product AS C
			ON P.product_id = C.product_id
		WHERE P.copy_no = 1;  -- keep one copy of each product
		-- Row count, duration and warnings, as in carriers
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		SELECT @bronze_count = COUNT(*) FROM bronze.sc_products;
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into silver.sc_products';
		IF @row_count < @bronze_count
			PRINT '>> NOTE: ' + CAST(@bronze_count - @row_count AS NVARCHAR) + ' rows removed during cleaning';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR) + ' (Bronze rows: ' + CAST(@bronze_count AS NVARCHAR) + ')';
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';



		-- ------------------------------------------------------
		-- silver.sc_supplier_deliveries
		-- ------------------------------------------------------
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating table: silver.sc_supplier_deliveries';
		TRUNCATE TABLE silver.sc_supplier_deliveries;

		PRINT '>> Inserting data into: silver.sc_supplier_deliveries';
		-- Number the copies of each PO line so only the first copy is kept
		WITH numbered_po_lines AS (
		SELECT 
			po_id,
			po_line_no,
			po_date,
			supplier_id,
			warehouse_id,
			product_id,
			ordered_qty,
			unit_cost,
			promised_date,
			received_date,
			received_qty,
			rejected_qty,
			po_status,
			ROW_NUMBER() OVER(PARTITION BY po_id, po_line_no 
				ORDER BY po_id) AS copy_no
		FROM bronze.sc_supplier_deliveries
		)
		INSERT INTO silver.sc_supplier_deliveries (
			po_id,
			po_line_no,
			po_date,
			supplier_id,
			warehouse_id,
			product_id,
			ordered_qty,
			unit_cost,
			promised_date,
			received_date,
			received_qty,
			rejected_qty,
			po_status
		)
		SELECT 
			po_id,
			TRY_CAST(po_line_no AS INT) AS po_line_no,
			-- Read slash dates as day first (style 103), other formats directly
			CASE 
				WHEN po_date LIKE '%/%' THEN TRY_CONVERT(DATE, po_date, 103)
				ELSE TRY_CAST(po_date AS DATE)
			END AS po_date,
			-- Bring every supplier_id to the SUP + 3 digits format
			CASE
				WHEN supplier_id LIKE 'SUP-%' THEN UPPER(REPLACE(supplier_id, '-', ''))
				WHEN LEN(supplier_id) = 4     THEN 'SUP00' + RIGHT(supplier_id, 1)
				WHEN LEN(supplier_id) = 5     THEN 'SUP0' + RIGHT(supplier_id, 2)
				ELSE UPPER(supplier_id)
			END AS supplier_id,
			warehouse_id,
			product_id,
			TRY_CAST(ordered_qty AS INT) AS ordered_qty,
			TRY_CAST(unit_cost AS DECIMAL(10,2)) AS unit_cost,
			CASE 
				WHEN promised_date LIKE '%/%' THEN TRY_CONVERT(DATE, promised_date, 103)
				ELSE TRY_CAST(promised_date AS DATE)
			END AS promised_date,
			CASE 
				WHEN received_date LIKE '%/%' THEN TRY_CONVERT(DATE, received_date, 103)
				ELSE TRY_CAST(received_date AS DATE)
			END AS received_date,
			TRY_CAST(received_qty AS INT) AS received_qty,
			-- An empty rejected quantity on a received line means nothing was rejected
			CASE 
				WHEN rejected_qty IS NULL AND received_qty IS NOT NULL THEN 0
				ELSE TRY_CAST(rejected_qty AS INT)
			END AS rejected_qty,
			-- One spelling per status, with short forms changed to full words
			CASE UPPER(TRIM(po_status))
				WHEN 'RCVD'      THEN 'RECEIVED'
				WHEN 'PART RCVD' THEN 'PARTIALLY RECEIVED'
				WHEN 'PARTIAL'   THEN 'PARTIALLY RECEIVED'
				WHEN 'CANCELED'  THEN 'CANCELLED'
				ELSE UPPER(TRIM(po_status))
			END AS po_status
		FROM numbered_po_lines
		WHERE copy_no = 1;  -- keep one copy of each PO line
		-- Row count, duration and warnings, as in carriers
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		SELECT @bronze_count = COUNT(*) FROM bronze.sc_supplier_deliveries;
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into silver.sc_supplier_deliveries';
		IF @row_count < @bronze_count
			PRINT '>> NOTE: ' + CAST(@bronze_count - @row_count AS NVARCHAR) + ' rows removed during cleaning';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR) + ' (Bronze rows: ' + CAST(@bronze_count AS NVARCHAR) + ')';
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';



		-- ------------------------------------------------------
		-- silver.sc_suppliers
		-- ------------------------------------------------------
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating table: silver.sc_suppliers';
		TRUNCATE TABLE silver.sc_suppliers;

		PRINT '>> Inserting data into: silver.sc_suppliers';
		-- Number the copies of each supplier so only the first copy is kept
		WITH numbered_suppliers AS (
		SELECT 
			supplier_id,
			supplier_name,
			city,
			state,
			contact_email,
			phone,
			ROW_NUMBER() OVER(PARTITION BY supplier_id
				ORDER BY supplier_id) AS copy_no
		FROM bronze.sc_suppliers
		)
		INSERT INTO silver.sc_suppliers (
			supplier_id,
			supplier_name,
			city,
			state,
			contact_email,
			phone
		)
		SELECT 
			supplier_id,
			-- Remove end spaces and double spaces
			REPLACE(TRIM(supplier_name), '  ', ' ') AS supplier_name,
			-- Capitals, with the old city name changed to the current one
			CASE UPPER(TRIM(city))
				WHEN 'MYSORE' THEN 'MYSURU'
				ELSE UPPER(TRIM(city))
			END AS city,
			UPPER(TRIM(state)) AS state,
			-- Emails in lowercase
			LOWER(contact_email) AS contact_email,
			-- Remove spaces, plus signs and dashes, then keep the last 10 digits
			RIGHT(REPLACE(REPLACE(REPLACE(phone, ' ', ''), '+', ''), '-', ''), 10) AS phone
		FROM numbered_suppliers
		WHERE copy_no = 1;  -- keep one copy of each supplier
		-- Row count, duration and warnings, as in carriers
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		SELECT @bronze_count = COUNT(*) FROM bronze.sc_suppliers;
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into silver.sc_suppliers';
		IF @row_count < @bronze_count
			PRINT '>> NOTE: ' + CAST(@bronze_count - @row_count AS NVARCHAR) + ' rows removed during cleaning';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR) + ' (Bronze rows: ' + CAST(@bronze_count AS NVARCHAR) + ')';
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';


		-- ======================================================
		-- Warehouse tables
		-- ======================================================
		PRINT '--------------------------------------------------------';
		PRINT 'Loading Warehouse Tables';
		PRINT '--------------------------------------------------------';

		-- ------------------------------------------------------
		-- silver.sc_stock_levels
		-- ------------------------------------------------------
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating table: silver.sc_stock_levels';
		TRUNCATE TABLE silver.sc_stock_levels;

		PRINT '>> Inserting data into: silver.sc_stock_levels';
		INSERT INTO silver.sc_stock_levels (
			snapshot_date,
			warehouse_id,
			product_id,
			on_hand_qty
		)
		SELECT 
			TRY_CAST(snapshot_date AS DATE) AS snapshot_date,
			warehouse_id,
			-- Bring every product_id to the P + 4 digits format, in capitals
			CASE 
				WHEN LEN(TRIM(product_id)) = 2 THEN 'P000' + RIGHT(TRIM(product_id), 1)
				WHEN LEN(TRIM(product_id)) = 3 THEN 'P00' + RIGHT(TRIM(product_id), 2)
				WHEN LEN(TRIM(product_id)) = 4 THEN 'P0' + RIGHT(TRIM(product_id), 3)
				ELSE UPPER(TRIM(product_id))
			END AS product_id,
			-- Remove a wrong minus sign from stock counts
			ABS(TRY_CAST(on_hand_qty AS INT)) AS on_hand_qty
		FROM bronze.sc_stock_levels;
		-- Row count, duration and warnings, as in carriers
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		SELECT @bronze_count = COUNT(*) FROM bronze.sc_stock_levels;
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into silver.sc_stock_levels';
		IF @row_count < @bronze_count
			PRINT '>> NOTE: ' + CAST(@bronze_count - @row_count AS NVARCHAR) + ' rows removed during cleaning';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR) + ' (Bronze rows: ' + CAST(@bronze_count AS NVARCHAR) + ')';
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';


		-- ------------------------------------------------------
		-- silver.sc_stock_movements
		-- ------------------------------------------------------
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating table: silver.sc_stock_movements';
		TRUNCATE TABLE silver.sc_stock_movements;

		PRINT '>> Inserting data into: silver.sc_stock_movements';
		INSERT INTO silver.sc_stock_movements (
			movement_id,
			movement_timestamp,
			movement_type,
			warehouse_id,
			product_id,
			quantity,
			reference_id
		)
		SELECT 
			movement_id,
			-- Read slash dates as day first (style 103) and the rest as yyyy-mm-dd hh:mi:ss (style 120)
			CASE 
				WHEN movement_timestamp LIKE '%/%' THEN TRY_CONVERT(DATETIME, movement_timestamp, 103)
				ELSE TRY_CONVERT(DATETIME, movement_timestamp, 120)
			END AS movement_timestamp,
			-- Short forms changed to full words
			CASE UPPER(TRIM(movement_type))
				WHEN 'ADJ'  THEN 'ADJUSTMENT'
				WHEN 'DSP'  THEN 'DISPATCH'
				WHEN 'RCPT' THEN 'RECEIPT'
				ELSE UPPER(TRIM(movement_type))
			END AS movement_type,
			warehouse_id,
			product_id,
			TRY_CAST(quantity AS INT) AS quantity,
			reference_id
		FROM bronze.sc_stock_movements;
		-- Row count, duration and warnings, as in carriers
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		SELECT @bronze_count = COUNT(*) FROM bronze.sc_stock_movements;
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into silver.sc_stock_movements';
		IF @row_count < @bronze_count
			PRINT '>> NOTE: ' + CAST(@bronze_count - @row_count AS NVARCHAR) + ' rows removed during cleaning';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR) + ' (Bronze rows: ' + CAST(@bronze_count AS NVARCHAR) + ')';
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';



		
		-- ------------------------------------------------------
		-- silver.sc_stock_levels: rebuild missing days
		-- Missing closing stock = previous day's stock + that day's movements.
		-- Runs after stock_movements because it adds up the clean movements.
		-- No TRUNCATE here: this step adds rows to the stock levels loaded above.
		-- ------------------------------------------------------
		SET @start_time = SYSDATETIME();
		PRINT '>> Filling missing days in: silver.sc_stock_levels';
		-- Net stock change for each product, warehouse and day
		WITH daily_net_movement AS (
		SELECT 
			warehouse_id,
			product_id,
			CAST(movement_timestamp AS DATE) AS movement_date,
			SUM(quantity) AS net_qty
		FROM silver.sc_stock_movements
		GROUP BY warehouse_id, 
			product_id, 
			CAST(movement_timestamp AS DATE)
		)
		INSERT INTO silver.sc_stock_levels (
			snapshot_date,
			warehouse_id,
			product_id,
			on_hand_qty
		)
		SELECT 
			DATEADD(DAY, 1, yesterday.snapshot_date) AS snapshot_date,
			yesterday.warehouse_id,
			yesterday.product_id,
			-- A day with no movements adds nothing to the previous day's stock
			yesterday.on_hand_qty + 
			CASE 
				WHEN movement.net_qty IS NULL THEN 0 
				ELSE movement.net_qty 
			END AS on_hand_qty
		FROM silver.sc_stock_levels AS yesterday
		-- Look for the next day's row of the same product and warehouse
		LEFT JOIN silver.sc_stock_levels AS today
			ON today.warehouse_id = yesterday.warehouse_id
			AND today.product_id = yesterday.product_id
			AND today.snapshot_date = DATEADD(DAY, 1, yesterday.snapshot_date)
		-- Bring in the movements of that next day
		LEFT JOIN daily_net_movement AS movement
			ON movement.warehouse_id = yesterday.warehouse_id
			AND movement.product_id = yesterday.product_id
			AND movement.movement_date = DATEADD(DAY, 1, yesterday.snapshot_date)
		WHERE today.snapshot_date IS NULL  -- build the row only where the next day is missing
			AND yesterday.snapshot_date < '2025-12-31';  -- the day after the last date is outside the data
		-- Rows added and duration
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		PRINT '>> Rows Added: ' + CAST(@row_count AS NVARCHAR);
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';


		-- ------------------------------------------------------
		-- silver.sc_warehouses
		-- ------------------------------------------------------
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating table: silver.sc_warehouses';
		TRUNCATE TABLE silver.sc_warehouses;

		PRINT '>> Inserting data into: silver.sc_warehouses';
		INSERT INTO silver.sc_warehouses (
			warehouse_id,
			warehouse_name,
			city,
			state,
			region,
			capacity_units
		)
		SELECT 
			warehouse_id,
			-- Fix names in the wrong case and remove extra spaces
			CASE 
				WHEN UPPER(TRIM(warehouse_name)) = 'HYDERABAD HUB' THEN 'Hyderabad Hub'
				WHEN UPPER(TRIM(warehouse_name)) = 'MUMBAI HUB'    THEN 'Mumbai Hub'
				ELSE REPLACE(TRIM(warehouse_name), '  ', ' ')
			END AS warehouse_name,
			-- Capitals, with the old city name changed to the current one
			CASE UPPER(TRIM(city))
				WHEN 'GURGAON' THEN 'GURUGRAM'
				ELSE UPPER(TRIM(city))
			END AS city,
			UPPER(TRIM(state)) AS state,
			UPPER(TRIM(region)) AS region,
			-- Remove the word "units" before converting to a number
			TRY_CAST(TRIM(REPLACE(UPPER(capacity_units), 'UNITS', '')) AS INT) AS capacity_units
		FROM bronze.sc_warehouses;
		-- Row count, duration and warnings, as in carriers
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		SELECT @bronze_count = COUNT(*) FROM bronze.sc_warehouses;
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into silver.sc_warehouses';
		IF @row_count < @bronze_count
			PRINT '>> NOTE: ' + CAST(@bronze_count - @row_count AS NVARCHAR) + ' rows removed during cleaning';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR) + ' (Bronze rows: ' + CAST(@bronze_count AS NVARCHAR) + ')';
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';

		-- Total time for the whole load
		SET @batch_end = SYSDATETIME();
		PRINT '================================================';
		PRINT 'Silver layer loaded';
		PRINT 'Total Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @batch_start, @batch_end) AS NVARCHAR) + ' ms';
		PRINT '================================================';
	
	END TRY
	-- If any step fails, print the error details, then pass the error on so the run is marked as failed
	BEGIN CATCH
		PRINT '================================================';
		PRINT 'Error while loading the Silver layer';
		PRINT 'Error message: '  + ERROR_MESSAGE();
		PRINT 'Error number: '   + CAST(ERROR_NUMBER() AS NVARCHAR);
		PRINT 'Error severity: ' + CAST(ERROR_SEVERITY() AS NVARCHAR);
		PRINT 'Error state: '    + CAST(ERROR_STATE() AS NVARCHAR);
		PRINT 'Error line: '     + CAST(ERROR_LINE() AS NVARCHAR);
		PRINT '================================================';
		THROW;
	END CATCH
END





	








