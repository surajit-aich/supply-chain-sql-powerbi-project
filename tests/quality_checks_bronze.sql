/*
===============================================================================
Quality Checks: Bronze Layer
===============================================================================
Script purpose:
    The bronze tables hold the raw files exactly as they arrived, with every
    column stored as text. Before any cleaning, this script checks each table
    to find out what is wrong with the data. What these checks find decides
    the fixes written in silver.load_silver.

	Checks between tables, such as whether every product on an order exists
    in products, run after cleaning in a separate script,
    quality_checks_silver.sql. The one exception is the carrier_id pre-check
    here, because its result decided how carrier_id is cleaned.

How the script is organised:
    Tables are checked one at a time, in this order:
        carriers, customer_orders, products, supplier_deliveries, suppliers,
        stock_levels, stock_movements, warehouses

    Inside each table, the columns are checked in the same order of groups.
    A table skips any group it does not have.
        Key           duplicates, missing values, spaces, length and format
        Foreign keys  missing values, spaces, length and format
        Text          missing values, extra and double spaces, letter case
        Categories    every spelling of each value, to find case and
                      spelling variants
        Numbers       values that cannot be read as numbers, and values
                      that are impossible, such as a negative stock count
        Dates         missing values, date formats, and whether slash dates
                      are day first or month first
        Logic         rules between columns, such as a delivered quantity
                      never being more than the ordered quantity

How to read the results:
    Every query has an expectation line just above it.
    "Expectation: No Results" means the query should return no rows. Any row
    it does return is a problem to fix.
    Other queries return a short list to review, and their expectation line
    says what a clean result looks like.

Usage:
    Run after bronze.load_bronze has finished.
    Run each query on its own and compare the result with its expectation.
    This script only reads data and changes nothing.
===============================================================================
*/

-- Switch to the supply_chain_dwh database so the checks run in the right place
USE supply_chain_dwh;
GO

-- =============================================================================
-- Quality checks: bronze.sc_carriers
-- =============================================================================

-- carrier_id ------------------------------------------------------------------

-- Duplicate check: each carrier_id must appear only once
-- Expectation: No Results
SELECT 
	carrier_id,
	COUNT(*) AS total_carriers
FROM bronze.sc_carriers
GROUP BY carrier_id
HAVING COUNT(*) > 1;


-- Missing and spacing check: no NULL, blank, or spaces at the start or end
-- Expectation: No Results
SELECT *
FROM bronze.sc_carriers
WHERE carrier_id IS NULL OR 
	carrier_id = '' OR 
	DATALENGTH(carrier_id) != DATALENGTH(TRIM(carrier_id));


-- Format check: every carrier_id follows the same pattern and length
-- Expectation: two letters followed by two digits, length 4 for every value
SELECT DISTINCT 
	carrier_id,
	LEN(carrier_id) AS id_length
FROM bronze.sc_carriers;


-- carrier_name ----------------------------------------------------------------

-- Missing and spacing check: no NULL, blank, spaces at the ends or double spaces inside
-- Expectation: No Results
SELECT * 
FROM bronze.sc_carriers
WHERE carrier_name IS NULL OR 
	carrier_name = '' OR 
	DATALENGTH(carrier_name) != DATALENGTH(TRIM(carrier_name)) OR
	carrier_name LIKE '%  %';


-- Duplicate check: each carrier name must appear only once
-- Expectation: No Results
SELECT 
	carrier_name,
	COUNT(*) AS row_count
FROM bronze.sc_carriers
GROUP BY carrier_name
HAVING COUNT(*) > 1;


-- Consistency check: all names follow the same spelling and capitalisation style
-- Expectation: every name in the same style with no spelling mistakes
SELECT DISTINCT
	carrier_name 
FROM bronze.sc_carriers;


-- transport_mode --------------------------------------------------------------

-- Missing and spacing check: no NULL, blank, or spaces at the start or end
-- Expectation: No Results
SELECT *
FROM bronze.sc_carriers
WHERE transport_mode IS NULL OR
	transport_mode = '' OR
	DATALENGTH(transport_mode) != DATALENGTH(TRIM(transport_mode));


-- Allowed values check: every mode is Road, Air or Rail as per the data dictionary
-- Expectation: only Road, Air and Rail
SELECT
	transport_mode,
	COUNT(*) AS row_count
FROM bronze.sc_carriers
GROUP BY transport_mode;


-- Capitalisation check: each mode written the same way in every row
-- Note: GROUP BY above ignores case, so every row is read as stored
-- Expectation: each mode written exactly one way
SELECT DISTINCT carrier_id, transport_mode
FROM bronze.sc_carriers;


-- sla_on_time_target ----------------------------------------------------------

-- Missing and spacing check: no NULL, blank, or spaces at the start or end
-- Expectation: No Results
SELECT *
FROM bronze.sc_carriers
WHERE sla_on_time_target IS NULL OR
	sla_on_time_target = '' OR
	DATALENGTH(sla_on_time_target) != DATALENGTH(TRIM(sla_on_time_target));

-- Format and scale check: every value converts to a number between 0 and 1
-- Note: TRY_CAST returns NULL instead of an error when a value cannot convert
-- Expectation: no NULL in converted_value and every value between 0 and 1
SELECT
	carrier_id,
	sla_on_time_target,
	TRY_CAST(sla_on_time_target AS DECIMAL(10,4)) AS converted_value
FROM bronze.sc_carriers;


-- =============================================================================
-- Referential integrity pre-check: customer_orders to carriers
-- =============================================================================

-- True orphan check: every carrier_id in customer_orders matches a carrier code or a carrier name
-- Expectation: No Results
SELECT 
	order_id,
	order_line_no,
	carrier_id
FROM bronze.sc_customer_orders
WHERE carrier_id NOT IN 
	(SELECT carrier_id
	FROM bronze.sc_carriers
) AND 
	carrier_id NOT IN 
	(SELECT carrier_name 
	FROM bronze.sc_carriers);



-- =============================================================================
-- Quality checks: bronze.sc_customer_orders
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Key columns: order_id, order_line_no
-- -----------------------------------------------------------------------------

-- Duplicate check: each order_id and order_line_no pair should appear once
-- Expectation: No Results
SELECT
	order_id,
	order_line_no,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY order_id, order_line_no
HAVING COUNT(*) > 1;


-- Missing values and extra spaces in the key columns
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE order_id IS NULL OR order_id = '' OR
	DATALENGTH(order_id) != DATALENGTH(TRIM(order_id)) OR
	order_line_no IS NULL OR order_line_no = '' OR
	DATALENGTH(order_line_no) != DATALENGTH(TRIM(order_line_no));


-- Format check: every order_id has the same length
-- Expectation: One length only
SELECT
	LEN(order_id) AS id_length,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY LEN(order_id);


-- Value check: order_line_no holds whole numbers starting from 1
-- Expectation: Whole numbers from 1 upward, no text
SELECT
	order_line_no,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY order_line_no
ORDER BY order_line_no;


-- -----------------------------------------------------------------------------
-- ID columns: customer_id, warehouse_id, product_id, carrier_id
-- -----------------------------------------------------------------------------

-- Missing values and extra spaces in the ID columns
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE customer_id IS NULL OR customer_id = '' OR DATALENGTH(customer_id) != DATALENGTH(TRIM(customer_id)) OR
	warehouse_id IS NULL OR warehouse_id = '' OR DATALENGTH(warehouse_id) != DATALENGTH(TRIM(warehouse_id)) OR
	product_id IS NULL OR product_id = '' OR DATALENGTH(product_id) != DATALENGTH(TRIM(product_id)) OR
	carrier_id IS NULL OR carrier_id = '' OR DATALENGTH(carrier_id) != DATALENGTH(TRIM(carrier_id));


-- Format check: every customer_id has the same length
-- Expectation: One length only
SELECT LEN(customer_id) AS id_length, COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY LEN(customer_id);


-- Format check: every warehouse_id has the same length
-- Expectation: One length only
SELECT LEN(warehouse_id) AS id_length, COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY LEN(warehouse_id);


-- Format check: every product_id has the same length
-- Expectation: One length only
SELECT LEN(product_id) AS id_length, COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY LEN(product_id);


-- Format check: every carrier_id has the same length
-- Expectation: One length only
SELECT LEN(carrier_id) AS id_length, COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY LEN(carrier_id);



-- -----------------------------------------------------------------------------
-- Text columns: customer_city, customer_state
-- -----------------------------------------------------------------------------

-- Missing values, extra spaces and double spaces in customer_city
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE customer_city IS NULL OR customer_city = '' OR
	DATALENGTH(customer_city) != DATALENGTH(TRIM(customer_city)) OR
	customer_city LIKE '%  %';



-- Spelling check: each city is written in one style (case-sensitive list)
-- Expectation: One spelling per city
SELECT
	TRIM(customer_city) COLLATE Latin1_General_CS_AS AS customer_city,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY TRIM(customer_city) COLLATE Latin1_General_CS_AS
ORDER BY customer_city;


-- Name check: each city appears under one name only
-- Expectation: One name per city, no old or short names
SELECT
	UPPER(TRIM(customer_city)) AS city,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY UPPER(TRIM(customer_city))
ORDER BY city;


-- Missing values, extra spaces and double spaces in customer_state
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE customer_state IS NULL OR 
	customer_state = '' OR 
	DATALENGTH(customer_state) != DATALENGTH(TRIM(customer_state)) OR
	customer_state LIKE '%  %';


-- Spelling check: each state is written in one style (case-sensitive list)
-- Expectation: One spelling per state
SELECT
	TRIM(customer_state) COLLATE Latin1_General_CS_AS AS customer_state,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY TRIM(customer_state) COLLATE Latin1_General_CS_AS
ORDER BY customer_state;


-- Name check: each state appears under one name only
-- Expectation: One name per state
SELECT
	UPPER(TRIM(customer_state)) AS state,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY UPPER(TRIM(customer_state))
ORDER BY state;


-- -----------------------------------------------------------------------------
-- Category columns: region, order_status
-- -----------------------------------------------------------------------------

-- Missing values, extra spaces and double spaces in region
-- Expectation: No Results
SELECT * 
FROM bronze.sc_customer_orders 
WHERE region IS NULL OR region = '' OR
	DATALENGTH(region) != DATALENGTH(TRIM(region)) OR 
	region LIKE '%  %';


-- Spelling check: each region is written in one style (case-sensitive list)
-- Expectation: One spelling per region
SELECT
	TRIM(region) COLLATE Latin1_General_CS_AS AS region,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY TRIM(region) COLLATE Latin1_General_CS_AS
ORDER BY region;


-- Allowed values: region holds only the values in the data dictionary
-- Expectation: North, South, East, West, Central only
SELECT
	UPPER(TRIM(region)) AS region,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY UPPER(TRIM(region))
ORDER BY region;

-- Missing values, extra spaces and double spaces in order_status
-- Expectation: No Results
SELECT 
	order_status
FROM bronze.sc_customer_orders
WHERE order_status IS NULL OR 
	order_status = '' OR 
	DATALENGTH(order_status) != DATALENGTH(TRIM(order_status)) OR
	order_status LIKE '%  %';


-- Spelling check: each status is written in one style (case-sensitive list)
-- Expectation: One spelling per status
SELECT
	TRIM(order_status) COLLATE Latin1_General_CS_AS AS order_status,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY TRIM(order_status) COLLATE Latin1_General_CS_AS
ORDER BY order_status;


-- Allowed values: order_status holds only the values in the data dictionary
-- Expectation: Delivered, Partially Delivered, Cancelled, In Transit only
SELECT
	UPPER(TRIM(order_status)) AS order_status,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
GROUP BY UPPER(TRIM(order_status))
ORDER BY order_status;

-- -----------------------------------------------------------------------------
-- Number columns: ordered_qty, delivered_qty, unit_price, discount, freight_cost
-- -----------------------------------------------------------------------------

-- Missing values, extra spaces, zero or negative ordered_qty
-- Expectation: No Results
SELECT * 
FROM bronze.sc_customer_orders
WHERE ordered_qty IS NULL OR ordered_qty = '' OR
	DATALENGTH(ordered_qty) != DATALENGTH(TRIM(ordered_qty)) OR
	TRY_CAST(ordered_qty AS INT) <= 0;


-- Type check: ordered_qty values that cannot be read as whole numbers
-- Expectation: No Results
SELECT 
	ordered_qty,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
WHERE TRY_CAST(TRIM(ordered_qty) AS INT) IS NULL
GROUP BY ordered_qty
ORDER BY row_count DESC;


-- Outlier limit: average plus three standard deviations of ordered_qty
-- Expectation: Upper limit used by the next check
SELECT 
	AVG(TRY_CAST(TRIM(ordered_qty) AS DECIMAL(10,2))) AS avg_qty,
	ROUND(STDEV(TRY_CAST(TRIM(ordered_qty) AS DECIMAL(10,2))),2) AS stdev_qty,
	ROUND(AVG(TRY_CAST(TRIM(ordered_qty) AS DECIMAL(10,2)))
		+ 3 * STDEV(TRY_CAST(TRIM(ordered_qty) AS DECIMAL(10,2))), 2) AS upper_limit
FROM bronze.sc_customer_orders;


-- Outlier check: ordered_qty values above the upper limit from the query above
-- Expectation: Values above the limit are reviewed, not deleted
SELECT 
	TRY_CAST(TRIM(ordered_qty) AS INT) AS qty,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
WHERE TRY_CAST(TRIM(ordered_qty) AS INT) > 89.13
GROUP BY TRY_CAST(TRIM(ordered_qty) AS INT)
ORDER BY qty DESC;


-- Extra spaces, blank text or negative delivered_qty (empty is valid for In Transit)
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE delivered_qty = '' OR
	DATALENGTH(delivered_qty) != DATALENGTH(TRIM(delivered_qty)) OR
	TRY_CAST(delivered_qty AS INT) < 0;


-- Type check: delivered_qty values that cannot be read as whole numbers
-- Expectation: No Results
SELECT
	delivered_qty,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
WHERE TRY_CAST(TRIM(delivered_qty) AS INT) IS NULL AND
	delivered_qty IS NOT NULL
GROUP BY delivered_qty
ORDER BY row_count DESC;


-- Missing values, extra spaces, zero or negative unit_price
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE unit_price IS NULL OR unit_price = '' OR
	DATALENGTH(unit_price) != DATALENGTH(TRIM(unit_price)) OR
	TRY_CAST(unit_price AS DECIMAL(10,4)) <= 0;


-- Type check: unit_price values that cannot be read as numbers
-- Expectation: No Results
SELECT TOP 20
	unit_price,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
WHERE TRY_CAST(TRIM(unit_price) AS DECIMAL(10,4)) IS NULL
GROUP BY unit_price
ORDER BY row_count DESC;


-- Outlier limit: average plus three standard deviations of unit_price (after removing Rs.)
-- Expectation: Upper limit used by the next check
SELECT
	ROUND(AVG(TRY_CAST(TRIM(REPLACE(unit_price, 'Rs.', '')) AS DECIMAL(10,2))), 2) AS avg_price,
	ROUND(STDEV(TRY_CAST(TRIM(REPLACE(unit_price, 'Rs.', '')) AS DECIMAL(10,2))), 2) AS stdev_price,
	ROUND(AVG(TRY_CAST(TRIM(REPLACE(unit_price, 'Rs.', '')) AS DECIMAL(10,2)))
		+ 3 * STDEV(TRY_CAST(TRIM(REPLACE(unit_price, 'Rs.', '')) AS DECIMAL(10,2))), 2) AS upper_limit
FROM bronze.sc_customer_orders;


-- Outlier check: unit_price values above the upper limit from the query above
-- Expectation: Values above the limit are reviewed, not deleted
SELECT
	TRY_CAST(TRIM(REPLACE(unit_price, 'Rs.', '')) AS DECIMAL(10,2)) AS price,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
WHERE TRY_CAST(TRIM(REPLACE(unit_price, 'Rs.', '')) AS DECIMAL(10,2)) > 2103.68
GROUP BY TRY_CAST(TRIM(REPLACE(unit_price, 'Rs.', '')) AS DECIMAL(10,2))
ORDER BY price DESC;


-- Missing values, extra spaces or negative discount (zero is valid, no discount)
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE discount IS NULL OR
	discount = '' OR
	DATALENGTH(discount) != DATALENGTH(TRIM(discount)) OR
	TRY_CAST(discount AS DECIMAL(10,4)) < 0;


-- Type check: discount values that cannot be read as numbers
-- Expectation: No Results
SELECT 
	discount,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
WHERE TRY_CAST(discount AS DECIMAL(10,4)) IS NULL
GROUP BY discount
ORDER BY row_count DESC;


-- Range check: discount is a fraction, so it must stay below 1 (1 means 100 percent off)
-- Expectation: No Results
SELECT 
	TRY_CAST(discount AS DECIMAL(10,4)) AS discount_value,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
WHERE TRY_CAST(discount AS DECIMAL(10,4)) >= 1
GROUP BY TRY_CAST(discount AS DECIMAL(10,4));


-- Missing values, extra spaces or negative freight_cost (zero is valid for cancelled lines)
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE freight_cost IS NULL OR
	freight_cost = '' OR
	DATALENGTH(freight_cost) != DATALENGTH(TRIM(freight_cost)) OR
	TRY_CAST(freight_cost AS DECIMAL(10,2)) < 0;


-- Type check: freight_cost values that cannot be read as numbers
-- Expectation: No Results
SELECT
	freight_cost,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
WHERE TRY_CAST(freight_cost AS DECIMAL(10,2)) IS NULL
GROUP BY freight_cost
ORDER BY row_count DESC;


-- Outlier limit: average plus three standard deviations of freight_cost
-- Expectation: Upper limit used by the next check
SELECT
	ROUND(AVG(TRY_CAST(TRIM(freight_cost) AS DECIMAL(10,2))),2) AS avg_freight,
	ROUND(STDEV(TRY_CAST(TRIM(freight_cost) AS DECIMAL(10,2))),2) AS stdev_freight,
	ROUND(AVG(TRY_CAST(TRIM(freight_cost) AS DECIMAL(10,2))) + 3 * STDEV(TRY_CAST(freight_cost AS DECIMAL(10,2))),2) AS upper_limit
FROM bronze.sc_customer_orders;


-- Outlier check: lines with freight_cost above the upper limit, shown with quantity and carrier
-- Expectation: Values above the limit are reviewed, not deleted
SELECT
	order_id,
	order_line_no,
	ordered_qty,
	carrier_id,
	TRY_CAST(freight_cost AS DECIMAL(10,2)) AS freight_value
FROM bronze.sc_customer_orders
WHERE TRY_CAST(freight_cost AS DECIMAL(10,2)) > 1244.87
ORDER BY freight_value DESC;


-- -----------------------------------------------------------------------------
-- Date columns: order_date, promised_date, ship_date, delivered_date
-- -----------------------------------------------------------------------------

-- Missing values and extra spaces in order_date
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE order_date IS NULL OR
	order_date = '' OR
	DATALENGTH(order_date) != DATALENGTH(TRIM(order_date));


-- Style check: order_date values not written as yyyy-mm-dd, one example per style
-- Expectation: No Results
SELECT 
	LEN(order_date) AS value_length,
	COUNT(*) AS row_count,
	MIN(order_date) AS example_value
FROM bronze.sc_customer_orders
WHERE order_date NOT LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
GROUP BY LEN(order_date);


-- Day or month first: in slash dates, a part above 12 can only be the day
-- Expectation: Middle part never above 12, so the day comes first
SELECT
	COUNT(*) AS slash_rows,
	SUM(CASE WHEN TRY_CAST(LEFT(order_date, 2) AS INT) > 12 THEN 1 ELSE 0 END) AS first_part_above_12,
	SUM(CASE WHEN TRY_CAST(SUBSTRING(order_date, 4, 2) AS INT) > 12 THEN 1 ELSE 0 END) AS middle_part_above_12
FROM bronze.sc_customer_orders
WHERE order_date LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]';


-- Missing values and extra spaces in promised_date
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE promised_date IS NULL OR
	promised_date = '' OR
	DATALENGTH(promised_date) != DATALENGTH(TRIM(promised_date));


-- Style check: promised_date values not written as yyyy-mm-dd, one example per style
-- Expectation: No Results
SELECT
	LEN(promised_date) AS value_length,
	COUNT(*) AS row_count,
	MIN(promised_date) AS example_value
FROM bronze.sc_customer_orders
WHERE promised_date NOT LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
GROUP BY LEN(promised_date);


-- Day or month first: in slash dates, a part above 12 can only be the day
-- Expectation: Middle part never above 12, so the day comes first
SELECT
	COUNT(*) AS slash_rows,
	SUM(CASE WHEN TRY_CAST(LEFT(promised_date, 2) AS INT) > 12 THEN 1 ELSE 0 END) AS first_part_above_12,
	SUM(CASE WHEN TRY_CAST(SUBSTRING(promised_date, 4, 2) AS INT) > 12 THEN 1 ELSE 0 END) AS middle_part_above_12
FROM bronze.sc_customer_orders
WHERE promised_date LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]';


-- Extra spaces in ship_date (empty is valid for cancelled lines)
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE DATALENGTH(ship_date) != DATALENGTH(TRIM(ship_date));


-- Style check: ship_date values not written as yyyy-mm-dd, one example per style
-- Expectation: No Results
SELECT
	LEN(ship_date) AS value_length,
	COUNT(*) AS row_count,
	MIN(ship_date) AS example_value
FROM bronze.sc_customer_orders
WHERE ship_date NOT LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
GROUP BY LEN(ship_date);


-- Day or month first: in slash dates, a part above 12 can only be the day
-- Expectation: Middle part never above 12, so the day comes first
SELECT
	COUNT(*) AS slash_rows,
	SUM(CASE WHEN TRY_CAST(LEFT(ship_date, 2) AS INT) > 12 THEN 1 ELSE 0 END) AS first_part_above_12,
	SUM(CASE WHEN TRY_CAST(SUBSTRING(ship_date, 4, 2) AS INT) > 12 THEN 1 ELSE 0 END) AS middle_part_above_12
FROM bronze.sc_customer_orders
WHERE ship_date LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]';


-- Extra spaces in delivered_date (empty is valid for cancelled and in transit lines)
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE DATALENGTH(delivered_date) != DATALENGTH(TRIM(delivered_date));


-- Style check: delivered_date values not written as yyyy-mm-dd, one example per style
-- Expectation: No Results
SELECT
	LEN(delivered_date) AS value_length,
	COUNT(*) AS row_count,
	MIN(delivered_date) AS example_value
FROM bronze.sc_customer_orders
WHERE delivered_date NOT LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
GROUP BY LEN(delivered_date);


-- Day or month first: in slash dates, a part above 12 can only be the day
-- Expectation: Middle part never above 12, so the day comes first
SELECT
	COUNT(*) AS slash_rows,
	SUM(CASE WHEN TRY_CAST(LEFT(delivered_date, 2) AS INT) > 12 THEN 1 ELSE 0 END) AS first_part_above_12,
	SUM(CASE WHEN TRY_CAST(SUBSTRING(delivered_date, 4, 2) AS INT) > 12 THEN 1 ELSE 0 END) AS middle_part_above_12
FROM bronze.sc_customer_orders
WHERE delivered_date LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]';



-- -----------------------------------------------------------------------------
-- Logic checks: rules that compare two or more columns
-- -----------------------------------------------------------------------------

-- Consistency check: each city belongs to one state only
-- Expectation: No Results
SELECT
	UPPER(TRIM(customer_city)) AS city,
	COUNT(DISTINCT UPPER(TRIM(customer_state))) AS state_count
FROM bronze.sc_customer_orders
GROUP BY UPPER(TRIM(customer_city))
HAVING COUNT(DISTINCT UPPER(TRIM(customer_state))) > 1;

-- Consistency check: each city belongs to one region only
-- Expectation: No Results
SELECT
	UPPER(TRIM(customer_city)) AS city,
	COUNT(DISTINCT UPPER(TRIM(region))) AS region_count
FROM bronze.sc_customer_orders
GROUP BY UPPER(TRIM(customer_city))
HAVING COUNT(DISTINCT UPPER(TRIM(region))) > 1;

-- Logic check: on delivered lines, ordered_qty should equal delivered_qty
-- Expectation: No Results
SELECT
	order_id,
	order_line_no,
	ordered_qty,
	delivered_qty,
	order_status
FROM bronze.sc_customer_orders
WHERE UPPER(TRIM(order_status)) IN ('DELIVERED','DLVD') AND
	TRY_CAST(TRIM(ordered_qty) AS INT) != TRY_CAST(TRIM(delivered_qty) AS INT);

-- Logic check: partially delivered lines should have delivered more than 0 and less than ordered
-- Expectation: No Results
SELECT
	order_id,
	order_line_no,
	order_status,
	ordered_qty,
	delivered_qty
FROM bronze.sc_customer_orders
WHERE UPPER(TRIM(order_status)) IN ('PARTIALLY DELIVERED', 'PART DELIVERED', 'PARTIAL') AND
	(TRY_CAST(delivered_qty AS INT) <= 0 OR
	TRY_CAST(delivered_qty AS INT) >= TRY_CAST(ordered_qty AS INT));

-- Logic check: cancelled lines should have nothing delivered
-- Expectation: No Results
SELECT
	order_id,
	order_line_no,
	order_status,
	delivered_qty
FROM bronze.sc_customer_orders
WHERE UPPER(TRIM(order_status)) IN ('CANCELLED','CANCELED','CNCL') AND
	TRY_CAST(delivered_qty AS INT) != 0;

-- Logic check: delivered_qty should never be more than ordered_qty
-- Expectation: No Results
SELECT *
FROM bronze.sc_customer_orders
WHERE TRY_CAST(TRIM(delivered_qty) AS INT) > TRY_CAST(TRIM(ordered_qty) AS INT);

-- Status check: only In Transit lines should have an empty delivered_qty
-- Expectation: In Transit only
SELECT
	order_status,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
WHERE delivered_qty IS NULL
GROUP BY order_status;

-- Status check: only cancelled lines should have an empty ship_date
-- Expectation: Cancelled only
SELECT
	UPPER(TRIM(order_status)) AS status,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
WHERE ship_date IS NULL OR ship_date = ''
GROUP BY UPPER(TRIM(order_status));

-- Status check: only cancelled and in transit lines should have an empty delivered_date
-- Expectation: Cancelled and In Transit only
SELECT
	UPPER(TRIM(order_status)) AS status,
	COUNT(*) AS row_count
FROM bronze.sc_customer_orders
WHERE delivered_date IS NULL OR delivered_date = ''
GROUP BY UPPER(TRIM(order_status));

-- Logic check: cancelled lines should have no freight cost
-- Expectation: No Results
SELECT
	order_id,
	order_line_no,
	order_status,
	freight_cost
FROM bronze.sc_customer_orders
WHERE UPPER(TRIM(order_status)) IN ('CANCELLED', 'CANCELED', 'CNCL') AND
	TRY_CAST(freight_cost AS DECIMAL(10,2)) != 0;


-- =============================================================================
-- Quality checks: bronze.sc_products
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Key column: product_id
-- -----------------------------------------------------------------------------

-- Duplicate check: each product_id should appear once
-- Expectation: No Results
SELECT 
	product_id,
	COUNT(*) AS duplicate_count
FROM bronze.sc_products
GROUP BY product_id
HAVING COUNT(*) > 1;


-- Missing values and extra spaces in product_id
-- Expectation: No Results
SELECT * 
FROM bronze.sc_products
WHERE product_id IS NULL OR
	product_id = '' OR
	DATALENGTH(product_id) != DATALENGTH(TRIM(product_id));


-- Format check: every product_id has the same length
-- Expectation: One length only
SELECT 
	LEN(product_id) AS id_length,
	COUNT(*) AS row_count
FROM bronze.sc_products
GROUP BY LEN(product_id);



-- -----------------------------------------------------------------------------
-- ID column: primary_supplier_id
-- -----------------------------------------------------------------------------

-- Missing values and extra spaces in primary_supplier_id
-- Expectation: No Results
SELECT *
FROM bronze.sc_products
WHERE primary_supplier_id IS NULL OR
	primary_supplier_id = '' OR 
	DATALENGTH(primary_supplier_id) != DATALENGTH(TRIM(primary_supplier_id));


-- Format check: every primary_supplier_id has the same length
-- Expectation: One length only
SELECT 
	LEN(primary_supplier_id) AS id_length,
	COUNT(*) AS row_count
FROM bronze.sc_products
GROUP BY LEN(primary_supplier_id);


-- -----------------------------------------------------------------------------
-- Text column: product_name
-- -----------------------------------------------------------------------------

-- Missing values, extra spaces and double spaces in product_name
-- Expectation: No Results
SELECT *
FROM bronze.sc_products
WHERE product_name IS NULL OR 
	product_name = '' OR 
	product_name LIKE '%  %' OR 
	DATALENGTH(product_name) != DATALENGTH(TRIM(product_name));

-- Style check: names written fully in capitals or fully in lowercase
-- Expectation: No Results
SELECT product_name
FROM bronze.sc_products
WHERE TRIM(product_name) = UPPER(TRIM(product_name)) COLLATE Latin1_General_CS_AS
   OR TRIM(product_name) = LOWER(TRIM(product_name)) COLLATE Latin1_General_CS_AS;



-- -----------------------------------------------------------------------------
-- Category columns: category, sub_category
-- -----------------------------------------------------------------------------

-- Missing values, extra spaces and double spaces in category and sub_category
-- Expectation: No Results
SELECT * 
FROM bronze.sc_products
WHERE category IS NULL OR 
	category = '' OR 
	category LIKE '%  %' OR
	DATALENGTH(category) != DATALENGTH(TRIM(category)) OR
	sub_category IS NULL OR sub_category = '' OR
	sub_category LIKE '%  %' OR 
	DATALENGTH(sub_category) != DATALENGTH(TRIM(sub_category));


-- Spelling check: each category is written in one style (case-sensitive list)
-- Expectation: One spelling per category
SELECT 
	TRIM(category) COLLATE Latin1_General_CS_AS AS category,
	COUNT(*) AS row_count
FROM bronze.sc_products
GROUP BY TRIM(category) COLLATE Latin1_General_CS_AS
ORDER BY row_count;


-- Allowed values: category holds only the 5 categories in the business brief
-- Expectation: Five categories only
SELECT 
	UPPER(TRIM(category)) AS category,
	COUNT(*) AS row_count
FROM bronze.sc_products
GROUP BY UPPER(TRIM(category));


-- Spelling check: each sub_category is written in one style (case-sensitive list)
-- Expectation: One spelling per sub_category
SELECT 
	TRIM(sub_category) COLLATE Latin1_General_CS_AS AS sub_category,
	COUNT(*) AS row_count
FROM bronze.sc_products
GROUP BY TRIM(sub_category) COLLATE Latin1_General_CS_AS
ORDER BY row_count;


-- Name check: each sub_category appears under one name only
-- Expectation: One name per sub_category
SELECT 
	UPPER(TRIM(sub_category)) AS sub_category,
	COUNT(*) AS row_count
FROM bronze.sc_products
GROUP BY UPPER(TRIM(sub_category));


-- -----------------------------------------------------------------------------
-- Number columns: unit_cost, unit_price, reorder_point, safety_stock,
-- standard_lead_time_days, holding_cost_rate
-- -----------------------------------------------------------------------------

-- Missing values, extra spaces, zero or negative unit_cost
-- Expectation: No Results
SELECT *
FROM bronze.sc_products
WHERE unit_cost IS NULL OR 
	unit_cost = '' OR 
	DATALENGTH(unit_cost) != DATALENGTH(TRIM(unit_cost)) OR
	TRY_CAST(unit_cost AS DECIMAL(10,2)) <= 0;


-- Type check: unit_cost values that cannot be read as numbers
-- Expectation: No Results
SELECT 
	unit_cost,
	COUNT(*) AS row_count
FROM bronze.sc_products
WHERE TRY_CAST(TRIM(unit_cost) AS DECIMAL(10,2)) IS NULL
GROUP BY unit_cost
ORDER BY row_count DESC;



-- Missing values, extra spaces, zero or negative unit_price
-- Expectation: No Results
SELECT *
FROM bronze.sc_products
WHERE unit_price IS NULL OR 
	unit_price = '' OR 
	DATALENGTH(unit_price) != DATALENGTH(TRIM(unit_price)) OR
	TRY_CAST(unit_price AS DECIMAL(10,2)) <= 0;


-- Type check: unit_price values that cannot be read as numbers
-- Expectation: No Results
SELECT 
	unit_price,
	COUNT(*) AS row_count
FROM bronze.sc_products
WHERE TRY_CAST(TRIM(unit_price) AS DECIMAL(10,2)) IS NULL
GROUP BY unit_price
ORDER BY row_count DESC;


-- Missing values, extra spaces, zero or negative reorder_point
-- Expectation: No Results
SELECT *
FROM bronze.sc_products
WHERE reorder_point IS NULL OR 
	reorder_point = '' OR 
	DATALENGTH(reorder_point) != DATALENGTH(TRIM(reorder_point)) OR
	TRY_CAST(reorder_point AS INT) <= 0;


-- Type check: reorder_point values that cannot be read as whole numbers
-- Expectation: No Results
SELECT 
	reorder_point,
	COUNT(*) AS row_count
FROM bronze.sc_products
WHERE TRY_CAST(TRIM(reorder_point) AS INT) IS NULL
GROUP BY reorder_point
ORDER BY row_count DESC;


-- Missing values, extra spaces or negative safety_stock (zero is valid, no buffer kept)
-- Expectation: No Results
SELECT *
FROM bronze.sc_products
WHERE safety_stock IS NULL OR
	safety_stock = '' OR
	DATALENGTH(safety_stock) != DATALENGTH(TRIM(safety_stock)) OR
	TRY_CAST(safety_stock AS INT) < 0;


-- Type check: safety_stock values that cannot be read as whole numbers
-- Expectation: No Results
SELECT
	safety_stock,
	COUNT(*) AS row_count
FROM bronze.sc_products
WHERE TRY_CAST(TRIM(safety_stock) AS INT) IS NULL
GROUP BY safety_stock
ORDER BY row_count DESC;


-- Missing values, extra spaces, zero or negative standard_lead_time_days
-- Expectation: No Results
SELECT * 
FROM bronze.sc_products
WHERE standard_lead_time_days IS NULL OR 
	standard_lead_time_days = '' OR 
	DATALENGTH(standard_lead_time_days) != DATALENGTH(TRIM(standard_lead_time_days)) OR 
	TRY_CAST(standard_lead_time_days AS INT) <= 0;


-- Type check: standard_lead_time_days values that cannot be read as whole numbers
-- Expectation: No Results
SELECT
	standard_lead_time_days,
	COUNT(*) AS row_count
FROM bronze.sc_products
WHERE TRY_CAST(TRIM(standard_lead_time_days) AS INT) IS NULL
GROUP BY standard_lead_time_days
ORDER BY row_count DESC;


-- Value check: every lead time with its count, so an unrealistic value stands out
-- Expectation: Values above the usual range are reviewed, not deleted
SELECT
	TRY_CAST(standard_lead_time_days AS INT) AS lead_time_days,
	COUNT(*) AS row_count
FROM bronze.sc_products
GROUP BY TRY_CAST(standard_lead_time_days AS INT)
ORDER BY lead_time_days;


-- Missing values, extra spaces, zero or negative holding_cost_rate
-- Expectation: No Results
SELECT *
FROM bronze.sc_products
WHERE holding_cost_rate IS NULL OR 
	holding_cost_rate = '' OR 
	DATALENGTH(holding_cost_rate) != DATALENGTH(TRIM(holding_cost_rate)) OR 
	TRY_CAST(holding_cost_rate AS DECIMAL(10,2)) <= 0;


-- Type check: holding_cost_rate values that cannot be read as numbers
-- Expectation: No Results
SELECT
	holding_cost_rate,
	COUNT(*) AS row_count
FROM bronze.sc_products
WHERE TRY_CAST(TRIM(holding_cost_rate) AS DECIMAL(10,2)) IS NULL
GROUP BY holding_cost_rate
ORDER BY row_count DESC;


-- Range check: holding_cost_rate is a yearly fraction of unit_cost, so it must stay below 1
-- Expectation: No Results
SELECT
	TRY_CAST(holding_cost_rate AS DECIMAL(10,4)) AS holding_rate_value,
	COUNT(*) AS row_count
FROM bronze.sc_products
WHERE TRY_CAST(holding_cost_rate AS DECIMAL(10,4)) >= 1
GROUP BY TRY_CAST(holding_cost_rate AS DECIMAL(10,4));


-- -----------------------------------------------------------------------------
-- Logic checks: rules that compare two or more columns
-- -----------------------------------------------------------------------------

-- Logic check: the selling price should be above the purchase cost
-- Expectation: No Results
SELECT *
FROM bronze.sc_products
WHERE TRY_CAST(TRIM(REPLACE(unit_price, 'Rs.', '')) AS DECIMAL(10,2))
	<= TRY_CAST(unit_cost AS DECIMAL(10,2));


-- Logic check: safety_stock is part of the reorder point, so it should not be higher
-- Expectation: No Results
SELECT * 
FROM bronze.sc_products
WHERE TRY_CAST(safety_stock AS INT) >
	TRY_CAST(reorder_point AS INT);


-- Consistency check: each sub_category belongs to one category only
-- Expectation: No Results
SELECT
	UPPER(TRIM(sub_category)) AS sub_category,
	COUNT(DISTINCT UPPER(TRIM(category))) AS category_count
FROM bronze.sc_products
GROUP BY UPPER(TRIM(sub_category))
HAVING COUNT(DISTINCT UPPER(TRIM(category))) > 1;


-- Consistency check: each product name belongs to one product_id only
-- Expectation: No Results
SELECT
	REPLACE(TRIM(product_name), '  ', ' ') AS product_name,
	COUNT(DISTINCT product_id) AS product_count
FROM bronze.sc_products
GROUP BY REPLACE(TRIM(product_name), '  ', ' ')
HAVING COUNT(DISTINCT product_id) > 1;


-- ===============================================================
-- Quality checks: bronze.sc_supplier_deliveries
-- ===============================================================

-- ---------------------------------------------------------------
-- Key: po_id + po_line_no
-- ---------------------------------------------------------------

-- Find duplicate PO lines with the same po_id and po_line_no
-- Expectation: No Results
SELECT
	po_id,
	po_line_no,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
GROUP BY po_id, po_line_no
HAVING COUNT(*) > 1;


-- Find missing values and extra spaces in the key columns
-- Expectation: No Results
SELECT *
FROM bronze.sc_supplier_deliveries
WHERE po_id IS NULL OR po_id = '' OR
	DATALENGTH(po_id) != DATALENGTH(TRIM(po_id)) OR
	po_line_no IS NULL OR po_line_no = '' OR
	DATALENGTH(po_line_no) != DATALENGTH(TRIM(po_line_no));


-- Check that every po_id has the same length
-- Expectation: One length for all rows
SELECT
	LEN(po_id) AS id_length,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
GROUP BY LEN(po_id);


-- List the line numbers used on PO lines
-- Expectation: Whole numbers starting from 1
SELECT
	po_line_no,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
GROUP BY po_line_no
ORDER BY po_line_no;


-- ---------------------------------------------------------------
-- Foreign keys: supplier_id, warehouse_id, product_id
-- ---------------------------------------------------------------

-- Find missing values and extra spaces in the foreign key columns
-- Expectation: No Results
SELECT *
FROM bronze.sc_supplier_deliveries
WHERE supplier_id IS NULL OR supplier_id = '' OR DATALENGTH(supplier_id) != DATALENGTH(TRIM(supplier_id)) OR
	warehouse_id IS NULL OR warehouse_id = '' OR DATALENGTH(warehouse_id) != DATALENGTH(TRIM(warehouse_id)) OR
	product_id IS NULL OR product_id = '' OR DATALENGTH(product_id) != DATALENGTH(TRIM(product_id));


-- Check that every supplier_id has the same length
-- Expectation: One length for all rows
SELECT 
	LEN(supplier_id) AS id_length, 
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
GROUP BY LEN(supplier_id);


-- List supplier_id values with exact case to spot mixed formats
-- Expectation: One format for all values
SELECT
	supplier_id COLLATE Latin1_General_CS_AS AS supplier_id,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
GROUP BY supplier_id COLLATE Latin1_General_CS_AS
ORDER BY supplier_id;


-- Check that every warehouse_id has the same length
-- Expectation: One length for all rows
SELECT 
	LEN(warehouse_id) AS id_length, 
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
GROUP BY LEN(warehouse_id);


-- List warehouse_id values with exact case to spot mixed formats
-- Expectation: One format for all values
SELECT
	warehouse_id COLLATE Latin1_General_CS_AS AS warehouse_id,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
GROUP BY warehouse_id COLLATE Latin1_General_CS_AS
ORDER BY warehouse_id;


-- Check that every product_id has the same length
-- Expectation: One length for all rows
SELECT 
	LEN(product_id) AS id_length, 
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
GROUP BY LEN(product_id);


-- List product_id values with exact case to spot mixed formats
-- Expectation: One format for all values
SELECT
	product_id COLLATE Latin1_General_CS_AS AS product_id,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
GROUP BY product_id COLLATE Latin1_General_CS_AS
ORDER BY product_id;


-- ---------------------------------------------------------------
-- Category: po_status
-- ---------------------------------------------------------------

-- Find missing values, extra spaces and double spaces in po_status
-- Expectation: No Results
SELECT *
FROM bronze.sc_supplier_deliveries
WHERE po_status IS NULL OR
	po_status = '' OR
	DATALENGTH(po_status) != DATALENGTH(TRIM(po_status)) OR
	po_status LIKE '%  %';



-- List po_status values with exact case to spot case variants
-- Expectation: One spelling per status
SELECT
	TRIM(po_status) COLLATE Latin1_General_CS_AS AS po_status,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
GROUP BY TRIM(po_status) COLLATE Latin1_General_CS_AS
ORDER BY po_status;


-- List po_status values in capitals to spot spelling variants beyond case
-- Expectation: Only RECEIVED, PARTIALLY RECEIVED, OPEN and CANCELLED
SELECT
	UPPER(TRIM(po_status)) AS po_status,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
GROUP BY UPPER(TRIM(po_status))
ORDER BY po_status;


-- ---------------------------------------------------------------
-- Dates: po_date, promised_date, received_date
-- ---------------------------------------------------------------

-- Find missing values and extra spaces in po_date
-- Expectation: No Results
SELECT *
FROM bronze.sc_supplier_deliveries
WHERE po_date IS NULL OR
	po_date = '' OR
	DATALENGTH(po_date) != DATALENGTH(TRIM(po_date));


-- Find po_date values not in yyyy-mm-dd format, grouped by length with one example each
-- Expectation: No Results
SELECT
	LEN(po_date) AS value_length,
	COUNT(*) AS row_count,
	MIN(po_date) AS example_value
FROM bronze.sc_supplier_deliveries
WHERE po_date NOT LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
GROUP BY LEN(po_date);


-- Check whether slash dates in po_date are day first or month first
-- Expectation: One part never goes above 12, which shows the date order
SELECT
	COUNT(*) AS slash_rows,
	SUM(CASE 
			WHEN TRY_CAST(LEFT(po_date, 2) AS INT) > 12 THEN 1 
			ELSE 0 
		END) AS first_part_above_12,
	SUM(CASE 
			WHEN TRY_CAST(SUBSTRING(po_date, 4, 2) AS INT) > 12 THEN 1 
			ELSE 0 
		END) AS middle_part_above_12
FROM bronze.sc_supplier_deliveries
WHERE po_date LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]';


-- Find missing values and extra spaces in promised_date
-- Expectation: No Results
SELECT *
FROM bronze.sc_supplier_deliveries
WHERE promised_date IS NULL OR
	promised_date = '' OR
	DATALENGTH(promised_date) != DATALENGTH(TRIM(promised_date));


-- Find promised_date values not in yyyy-mm-dd format, grouped by length with one example each
-- Expectation: No Results
SELECT
	LEN(promised_date) AS value_length,
	COUNT(*) AS row_count,
	MIN(promised_date) AS example_value
FROM bronze.sc_supplier_deliveries
WHERE promised_date NOT LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
GROUP BY LEN(promised_date);


-- Check whether slash dates in promised_date are day first or month first
-- Expectation: One part never goes above 12, which shows the date order
SELECT
	COUNT(*) AS slash_rows,
	SUM(CASE WHEN TRY_CAST(LEFT(promised_date, 2) AS INT) > 12 THEN 1 ELSE 0 END) AS first_part_above_12,
	SUM(CASE WHEN TRY_CAST(SUBSTRING(promised_date, 4, 2) AS INT) > 12 THEN 1 ELSE 0 END) AS middle_part_above_12
FROM bronze.sc_supplier_deliveries
WHERE promised_date LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]';


-- Find empty text and extra spaces in received_date (NULL is allowed for Open and Cancelled lines)
-- Expectation: No Results
SELECT *
FROM bronze.sc_supplier_deliveries
WHERE DATALENGTH(received_date) != DATALENGTH(TRIM(received_date));


-- Find received_date values not in yyyy-mm-dd format, grouped by length with one example each
-- Expectation: No Results
SELECT
	LEN(received_date) AS value_length,
	COUNT(*) AS row_count,
	MIN(received_date) AS example_value
FROM bronze.sc_supplier_deliveries
WHERE received_date NOT LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
GROUP BY LEN(received_date);


-- Check whether slash dates in received_date are day first or month first
-- Expectation: One part never goes above 12, which shows the date order
SELECT
	COUNT(*) AS slash_rows,
	SUM(CASE WHEN TRY_CAST(LEFT(received_date, 2) AS INT) > 12 THEN 1 ELSE 0 END) AS first_part_above_12,
	SUM(CASE WHEN TRY_CAST(SUBSTRING(received_date, 4, 2) AS INT) > 12 THEN 1 ELSE 0 END) AS middle_part_above_12
FROM bronze.sc_supplier_deliveries
WHERE received_date LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]';



-- ---------------------------------------------------------------
-- Numbers: ordered_qty, unit_cost, received_qty, rejected_qty
-- ---------------------------------------------------------------

-- Find missing values, extra spaces and quantities of zero or less in ordered_qty
-- Expectation: No Results
SELECT *
FROM bronze.sc_supplier_deliveries
WHERE ordered_qty IS NULL OR ordered_qty = '' OR
	DATALENGTH(ordered_qty) != DATALENGTH(TRIM(ordered_qty)) OR
	TRY_CAST(ordered_qty AS INT) <= 0;


-- Find ordered_qty values that cannot convert to a whole number
-- Expectation: No Results
SELECT
	ordered_qty,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
WHERE TRY_CAST(TRIM(ordered_qty) AS INT) IS NULL
GROUP BY ordered_qty
ORDER BY row_count DESC;


-- Work out the average, spread and upper limit (average + 3 standard deviations) of ordered_qty
-- Expectation: Shows the limit used for the outlier review
SELECT
	ROUND(AVG(TRY_CAST(TRIM(ordered_qty) AS DECIMAL(10,2))), 2) AS avg_qty,
	ROUND(STDEV(TRY_CAST(TRIM(ordered_qty) AS DECIMAL(10,2))), 2) AS stdev_qty,
	ROUND(AVG(TRY_CAST(TRIM(ordered_qty) AS DECIMAL(10,2)))
		+ 3 * STDEV(TRY_CAST(TRIM(ordered_qty) AS DECIMAL(10,2))), 2) AS upper_limit
FROM bronze.sc_supplier_deliveries;


-- List ordered_qty values above the upper limit for review
-- Expectation: Review each value before deciding, outliers are not deleted
SELECT
	TRY_CAST(TRIM(ordered_qty) AS INT) AS qty,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
WHERE TRY_CAST(TRIM(ordered_qty) AS INT) > 809.76
GROUP BY TRY_CAST(TRIM(ordered_qty) AS INT)
ORDER BY qty DESC;


-- Find missing values, extra spaces and costs of zero or less in unit_cost
-- Expectation: No Results
SELECT *
FROM bronze.sc_supplier_deliveries
WHERE unit_cost IS NULL OR unit_cost = '' OR
	DATALENGTH(unit_cost) != DATALENGTH(TRIM(unit_cost)) OR
	TRY_CAST(unit_cost AS DECIMAL(10,2)) <= 0;


-- Find unit_cost values that cannot convert to a decimal number
-- Expectation: No Results
SELECT 
	unit_cost,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
WHERE TRY_CAST(TRIM(unit_cost) AS DECIMAL(10,2)) IS NULL
GROUP BY unit_cost
ORDER BY row_count DESC;


-- Find empty text, extra spaces and negative quantities in received_qty (NULL is checked in the logic group)
-- Expectation: No Results
SELECT *
FROM bronze.sc_supplier_deliveries
WHERE received_qty = '' OR
	DATALENGTH(received_qty) != DATALENGTH(TRIM(received_qty)) OR
	TRY_CAST(received_qty AS INT) < 0;


-- Find filled received_qty values that cannot convert to a whole number
-- Expectation: No Results
SELECT
	received_qty,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
WHERE TRY_CAST(TRIM(received_qty) AS INT) IS NULL
	AND received_qty IS NOT NULL
GROUP BY received_qty
ORDER BY row_count DESC;



-- Find empty text, extra spaces and negative quantities in rejected_qty (NULL is checked in the logic group)
-- Expectation: No Results
SELECT *
FROM bronze.sc_supplier_deliveries
WHERE rejected_qty = '' OR
	DATALENGTH(rejected_qty) != DATALENGTH(TRIM(rejected_qty)) OR
	TRY_CAST(rejected_qty AS INT) < 0;


-- Find filled rejected_qty values that cannot convert to a whole number
-- Expectation: No Results
SELECT
	rejected_qty,
	COUNT(*) AS row_count
FROM bronze.sc_supplier_deliveries
WHERE TRY_CAST(TRIM(rejected_qty) AS INT) IS NULL
	AND rejected_qty IS NOT NULL
GROUP BY rejected_qty
ORDER BY row_count DESC;


-- ---------------------------------------------------------------
-- Logic: rules between columns
-- ---------------------------------------------------------------

-- Check that received_date is empty only on Open and Cancelled lines
-- Expectation: No Results
SELECT 
	po_id,
	po_line_no,
	po_status,
	received_date
FROM bronze.sc_supplier_deliveries
WHERE (received_date IS NOT NULL AND 
	UPPER(TRIM(po_status)) IN ('OPEN', 'CANCELLED', 'CANCELED')) OR
	(received_date IS NULL AND 
	UPPER(TRIM(po_status)) IN ('PART RCVD','PARTIAL','PARTIALLY RECEIVED','RCVD','RECEIVED'));


-- Check that received_qty is empty only on Open and Cancelled lines
-- Expectation: No Results
SELECT 
	po_id, 
	po_line_no, 
	po_status, 
	received_qty
FROM bronze.sc_supplier_deliveries
WHERE (received_qty IS NOT NULL AND UPPER(TRIM(po_status)) IN ('OPEN', 'CANCELLED', 'CANCELED'))
	OR (received_qty IS NULL AND UPPER(TRIM(po_status)) IN ('PART RCVD', 'PARTIAL', 'PARTIALLY RECEIVED', 'RCVD', 'RECEIVED'));


-- Check that rejected_qty is empty only on Open and Cancelled lines
-- Expectation: No Results
SELECT
	po_id, 
	po_line_no, 
	po_status, 
	rejected_qty
FROM bronze.sc_supplier_deliveries
WHERE (rejected_qty IS NOT NULL AND UPPER(TRIM(po_status)) IN ('OPEN', 'CANCELLED', 'CANCELED'))
	OR (rejected_qty IS NULL AND UPPER(TRIM(po_status)) IN ('PART RCVD', 'PARTIAL', 'PARTIALLY RECEIVED', 'RCVD', 'RECEIVED'));


-- Check that Received lines got the full ordered quantity
-- Expectation: No Results
SELECT 
	po_id,
	po_line_no,
	po_status,
	ordered_qty,
	received_qty
FROM bronze.sc_supplier_deliveries
WHERE TRY_CAST(ordered_qty AS INT) <> 
	TRY_CAST(received_qty AS INT) AND 
	UPPER(TRIM(po_status)) IN ('RECEIVED','RCVD');


-- Check that Partially Received lines got more than zero but less than the ordered quantity
-- Expectation: No Results
SELECT 
	po_id,
	po_line_no,
	po_status,
	ordered_qty,
	received_qty
FROM bronze.sc_supplier_deliveries
WHERE (TRY_CAST(received_qty AS INT) <= 0 OR
	TRY_CAST(received_qty AS INT) >= TRY_CAST(ordered_qty AS INT)) AND
	(UPPER(TRIM(po_status)) IN ('PARTIALLY RECEIVED','PARTIAL','PART RCVD'));


-- Check that rejected_qty is never more than received_qty
-- Expectation: No Results
SELECT 
	po_id,
	po_line_no,
	po_status,
	received_qty,
	rejected_qty
FROM bronze.sc_supplier_deliveries
WHERE TRY_CAST(rejected_qty AS INT) > 
	TRY_CAST(received_qty AS INT);


-- Check that each product has one unit_cost across all its PO lines
-- Expectation: No Results
SELECT 
	product_id,
	COUNT(DISTINCT unit_cost) AS cost_count
FROM bronze.sc_supplier_deliveries
GROUP BY product_id
HAVING COUNT(DISTINCT unit_cost) > 1;


-- ===============================================================
-- Quality checks: bronze.sc_suppliers
-- ===============================================================

-- ---------------------------------------------------------------
-- Key: supplier_id
-- ---------------------------------------------------------------

-- Find duplicate supplier_id values
-- Expectation: No Results
SELECT 
	supplier_id,
	COUNT(*) AS row_count
FROM bronze.sc_suppliers
GROUP BY supplier_id
HAVING COUNT(*) > 1;


-- Find missing values and extra spaces in supplier_id
-- Expectation: No Results
SELECT * 
FROM bronze.sc_suppliers
WHERE supplier_id IS NULL OR 
	supplier_id = '' OR 
	DATALENGTH(supplier_id) != DATALENGTH(TRIM(supplier_id));


-- Check that every supplier_id has the same length
-- Expectation: One length for all rows
SELECT 
	LEN(supplier_id) AS id_length,
	COUNT(*) AS row_count
FROM bronze.sc_suppliers
GROUP BY LEN(supplier_id);


-- List supplier_id values with exact case to spot mixed formats
-- Expectation: One format for all values
SELECT
	supplier_id COLLATE Latin1_General_CS_AS AS supplier_id,
	COUNT(*) AS row_count
FROM bronze.sc_suppliers
GROUP BY supplier_id COLLATE Latin1_General_CS_AS
ORDER BY supplier_id;


-- ---------------------------------------------------------------
-- Text: supplier_name, contact_email
-- ---------------------------------------------------------------

-- Find missing values, extra spaces and double spaces in supplier_name
-- Expectation: No Results
SELECT * 
FROM bronze.sc_suppliers
WHERE supplier_name IS NULL OR 
	supplier_name = '' OR
	DATALENGTH(supplier_name) != DATALENGTH(TRIM(supplier_name)) OR
	TRIM(supplier_name) LIKE '%  %';


-- Find supplier names written all in capitals or all in lowercase
-- Expectation: No Results
SELECT 
	supplier_id, 
	supplier_name
FROM bronze.sc_suppliers
WHERE supplier_name COLLATE Latin1_General_CS_AS = UPPER(supplier_name)
	OR supplier_name COLLATE Latin1_General_CS_AS = LOWER(supplier_name);



-- Find missing values and spaces in contact_email (an email never contains a space)
-- Expectation: No Results
SELECT 
	supplier_id, 
	contact_email
FROM bronze.sc_suppliers
WHERE contact_email IS NULL
	OR contact_email = ''
	OR contact_email LIKE '% %';


-- Find emails that are not fully lowercase
-- Expectation: No Results
SELECT 
	supplier_id, 
	contact_email
FROM bronze.sc_suppliers
WHERE contact_email COLLATE Latin1_General_CS_AS <> LOWER(contact_email);


-- Find emails that do not follow the basic name@domain.something format
-- Expectation: No Results
SELECT 
	supplier_id, 
	contact_email
FROM bronze.sc_suppliers
WHERE contact_email NOT LIKE '%_@_%._%';


-- ---------------------------------------------------------------
-- Categories: city, state
-- ---------------------------------------------------------------

-- Find missing values, extra spaces and double spaces in city
-- Expectation: No Results
SELECT * 
FROM bronze.sc_suppliers
WHERE city IS NULL OR 
	city = '' OR 
	DATALENGTH(city) != DATALENGTH(TRIM(city)) OR 
	TRIM(city) LIKE '%  %';


-- List city values with exact case to spot case variants and old city names
-- Expectation: One spelling per city, using current city names
SELECT
	TRIM(city) COLLATE Latin1_General_CS_AS AS city,
	COUNT(*) AS row_count
FROM bronze.sc_suppliers
GROUP BY TRIM(city) COLLATE Latin1_General_CS_AS
ORDER BY city;


-- Find missing values, extra spaces and double spaces in state
-- Expectation: No Results
SELECT * 
FROM bronze.sc_suppliers
WHERE state IS NULL OR 
	state = '' OR 
	DATALENGTH(state) != DATALENGTH(TRIM(state)) OR 
	TRIM(state) LIKE '%  %';


-- List state values with exact case to spot case variants and short forms
-- Expectation: One spelling per state
SELECT
	TRIM(state) COLLATE Latin1_General_CS_AS AS state,
	COUNT(*) AS row_count
FROM bronze.sc_suppliers
GROUP BY TRIM(state) COLLATE Latin1_General_CS_AS
ORDER BY state;


-- ---------------------------------------------------------------
-- Phone: phone (checked like an ID, not a number)
-- ---------------------------------------------------------------

-- Find missing values and spaces in phone
-- Expectation: No Results
SELECT *
FROM bronze.sc_suppliers
WHERE phone IS NULL
	OR phone = ''
	OR phone LIKE '% %';


-- Check that every phone has the same length
-- Expectation: One length of 10 for all rows
SELECT 
	LEN(phone) AS phone_length,
	COUNT(*) AS row_count
FROM bronze.sc_suppliers
GROUP BY LEN(phone);


-- Find phones that contain anything other than digits
-- Expectation: No Results
SELECT *
FROM bronze.sc_suppliers
WHERE phone LIKE '%[^0-9]%';



-- ---------------------------------------------------------------
-- Logic: rules between columns
-- ---------------------------------------------------------------

-- Check that each city belongs to only one state
-- Expectation: No Results
SELECT 
	TRIM(city) AS city,
	COUNT(DISTINCT TRIM(state)) AS state_count
FROM bronze.sc_suppliers
GROUP BY TRIM(city)
HAVING COUNT(DISTINCT TRIM(state)) > 1;


-- Check that each supplier name belongs to only one supplier_id
-- Expectation: No Results
SELECT 
	TRIM(supplier_name) AS supplier_name,
	COUNT(DISTINCT supplier_id) AS id_count
FROM bronze.sc_suppliers
GROUP BY TRIM(supplier_name)
HAVING COUNT(DISTINCT supplier_id) > 1;


-- Check that each email belongs to only one supplier_id
-- Expectation: No Results
SELECT 
	LOWER(contact_email) AS contact_email,
	COUNT(DISTINCT supplier_id) AS id_count
FROM bronze.sc_suppliers
GROUP BY LOWER(contact_email)
HAVING COUNT(DISTINCT supplier_id) > 1;



-- ===============================================================
-- Quality checks: bronze.sc_stock_levels
-- ===============================================================

-- ---------------------------------------------------------------
-- Key: snapshot_date + warehouse_id + product_id
-- ---------------------------------------------------------------

-- Find duplicate rows for the same day, warehouse and product (TRIM so leading spaces do not hide copies)
-- Expectation: No Results
SELECT 
	snapshot_date,
	warehouse_id,
	TRIM(product_id) AS product_id,
	COUNT(*) AS row_count
FROM bronze.sc_stock_levels
GROUP BY snapshot_date,
	warehouse_id,
	TRIM(product_id)
HAVING COUNT(*) > 1;


-- Find missing values and extra spaces in the key columns
-- Expectation: No Results
SELECT * 
FROM bronze.sc_stock_levels
WHERE snapshot_date IS NULL OR
	snapshot_date = '' OR 
	DATALENGTH(snapshot_date) != DATALENGTH(TRIM(snapshot_date)) OR
	warehouse_id IS NULL OR 
	warehouse_id = '' OR
	DATALENGTH(warehouse_id) != DATALENGTH(TRIM(warehouse_id)) OR
	product_id IS NULL OR
	product_id = '' OR
	DATALENGTH(product_id) != DATALENGTH(TRIM(product_id));


-- ---------------------------------------------------------------
-- Foreign keys: warehouse_id, product_id
-- ---------------------------------------------------------------

-- Check that every warehouse_id has the same length
-- Expectation: One length for all rows
SELECT 
	LEN(warehouse_id) AS id_length,
	COUNT(*) AS row_count
FROM bronze.sc_stock_levels
GROUP BY LEN(warehouse_id);


-- List warehouse_id values with exact case to spot mixed formats
-- Expectation: One format for all values
SELECT 
	warehouse_id COLLATE Latin1_General_CS_AS AS warehouse_id,
	COUNT(*) AS row_count
FROM bronze.sc_stock_levels
GROUP BY warehouse_id COLLATE Latin1_General_CS_AS
ORDER BY warehouse_id;


-- Check that every product_id has the same length after removing spaces
-- Expectation: One length for all rows
SELECT 
	LEN(TRIM(product_id)) AS id_length,
	COUNT(*) AS row_count
FROM bronze.sc_stock_levels
GROUP BY LEN(TRIM(product_id));


-- List product_id values with exact case to spot mixed formats
-- Expectation: One format for all values
SELECT
	TRIM(product_id) COLLATE Latin1_General_CS_AS AS product_id,
	COUNT(*) AS row_count
FROM bronze.sc_stock_levels
GROUP BY TRIM(product_id) COLLATE Latin1_General_CS_AS
ORDER BY product_id;


-- ---------------------------------------------------------------
-- Number: on_hand_qty
-- ---------------------------------------------------------------

-- Find missing values, extra spaces and negative stock in on_hand_qty (zero is allowed, it means out of stock)
-- Expectation: No Results
SELECT * 
FROM bronze.sc_stock_levels
WHERE on_hand_qty IS NULL OR 
	on_hand_qty = '' OR 
	DATALENGTH(on_hand_qty) != DATALENGTH(TRIM(on_hand_qty)) OR 
	TRY_CAST(on_hand_qty AS INT) < 0;


-- Find on_hand_qty values that cannot convert to a whole number
-- Expectation: No Results
SELECT
	on_hand_qty,
	COUNT(*) AS row_count
FROM bronze.sc_stock_levels
WHERE TRY_CAST(TRIM(on_hand_qty) AS INT) IS NULL
GROUP BY on_hand_qty
ORDER BY row_count DESC;


-- ---------------------------------------------------------------
-- Date: snapshot_date
-- ---------------------------------------------------------------

-- Find snapshot_date values not in yyyy-mm-dd format, grouped by length with one example each
-- Expectation: No Results
SELECT
	LEN(snapshot_date) AS value_length,
	COUNT(*) AS row_count,
	MIN(snapshot_date) AS example_value
FROM bronze.sc_stock_levels
WHERE snapshot_date NOT LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
GROUP BY LEN(snapshot_date);


-- Check whether slash dates in snapshot_date are day first or month first
-- Expectation: No slash dates, or one part never goes above 12
SELECT
	COUNT(*) AS slash_rows,
	SUM(
		CASE 
			WHEN TRY_CAST(LEFT(snapshot_date, 2) AS INT) > 12 THEN 1 
			ELSE 0 
		END) AS first_part_above_12,
	SUM(
		CASE 
			WHEN TRY_CAST(SUBSTRING(snapshot_date, 4, 2) AS INT) > 12 THEN 1 
			ELSE 0 
		END) AS middle_part_above_12
FROM bronze.sc_stock_levels
WHERE snapshot_date LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9]';


-- ---------------------------------------------------------------
-- Logic: every product at every warehouse every day
-- ---------------------------------------------------------------

-- Check that every day of the two years is present
-- Expectation: 731 days from 2024-01-01 to 2025-12-31
SELECT 
	COUNT(DISTINCT snapshot_date) AS total_days,
	MIN(snapshot_date) AS first_date,
	MAX(snapshot_date) AS last_date
FROM bronze.sc_stock_levels;


-- Find days where a warehouse recorded some products but not all 300
-- Expectation: No Results
SELECT 
	snapshot_date,
	warehouse_id,
	COUNT(*) AS row_count
FROM bronze.sc_stock_levels
GROUP BY snapshot_date,
	warehouse_id
HAVING COUNT(*) != 300;


-- Count the days recorded by each warehouse
-- Expectation: 731 days for every warehouse
SELECT 
	warehouse_id,
	COUNT(DISTINCT snapshot_date) AS total_days
FROM bronze.sc_stock_levels
GROUP BY warehouse_id;


-- Find days where one or more warehouses recorded no stock at all
-- Expectation: No Results
SELECT 
	snapshot_date,
	COUNT(DISTINCT warehouse_id) AS warehouse_count
FROM bronze.sc_stock_levels
GROUP BY snapshot_date
HAVING COUNT(DISTINCT warehouse_id) < 8;


-- ===============================================================
-- Quality checks: bronze.sc_stock_movements
-- ===============================================================

-- ---------------------------------------------------------------
-- Key: movement_id
-- ---------------------------------------------------------------

-- Find duplicate movement_id values
-- Expectation: No Results
SELECT 
	movement_id, 
	COUNT(*) AS row_count
FROM bronze.sc_stock_movements
GROUP BY movement_id
HAVING COUNT(*) > 1;


-- Find missing values and extra spaces in movement_id
-- Expectation: No Results
SELECT *
FROM bronze.sc_stock_movements
WHERE movement_id IS NULL
	OR movement_id = ''
	OR DATALENGTH(movement_id) != DATALENGTH(TRIM(movement_id));


-- Check that every movement_id has the same length, with one example
-- Expectation: One length for all rows
SELECT 
	LEN(movement_id) AS id_length,
	COUNT(*) AS row_count,
	MIN(movement_id) AS example_value
FROM bronze.sc_stock_movements
GROUP BY LEN(movement_id);


-- Find movement_id values with lowercase letters (every ID is unique, so a case-sensitive list would be too long)
-- Expectation: No Results
SELECT 
	movement_id
FROM bronze.sc_stock_movements
WHERE movement_id COLLATE Latin1_General_CS_AS <> UPPER(movement_id);


-- ---------------------------------------------------------------
-- Foreign keys: warehouse_id, product_id
-- ---------------------------------------------------------------

-- Find missing values and extra spaces in the foreign key columns
-- Expectation: No Results
SELECT *
FROM bronze.sc_stock_movements
WHERE warehouse_id IS NULL OR 
	warehouse_id = '' OR 
	DATALENGTH(warehouse_id) != DATALENGTH(TRIM(warehouse_id)) OR
	product_id IS NULL OR 
	product_id = '' OR 
	DATALENGTH(product_id) != DATALENGTH(TRIM(product_id));


-- Check that every warehouse_id has the same length
-- Expectation: One length for all rows
SELECT 
	LEN(warehouse_id) AS id_length, 
	COUNT(*) AS row_count
FROM bronze.sc_stock_movements
GROUP BY LEN(warehouse_id);


-- List warehouse_id values with exact case to spot mixed formats
-- Expectation: One format for all values
SELECT 
	warehouse_id COLLATE Latin1_General_CS_AS AS warehouse_id, 
	COUNT(*) AS row_count
FROM bronze.sc_stock_movements
GROUP BY warehouse_id COLLATE Latin1_General_CS_AS
ORDER BY warehouse_id;


-- Check that every product_id has the same length after removing spaces
-- Expectation: One length for all rows
SELECT 
	LEN(TRIM(product_id)) AS id_length, 
	COUNT(*) AS row_count
FROM bronze.sc_stock_movements
GROUP BY LEN(TRIM(product_id));


-- List product_id values with exact case to spot mixed formats
-- Expectation: One format for all values
SELECT 
	TRIM(product_id) COLLATE Latin1_General_CS_AS AS product_id, 
	COUNT(*) AS row_count
FROM bronze.sc_stock_movements
GROUP BY TRIM(product_id) COLLATE Latin1_General_CS_AS
ORDER BY product_id;



-- ---------------------------------------------------------------
-- Category: movement_type
-- ---------------------------------------------------------------

-- Find missing values, extra spaces and double spaces in movement_type
-- Expectation: No Results
SELECT *
FROM bronze.sc_stock_movements
WHERE movement_type IS NULL
	OR movement_type = ''
	OR DATALENGTH(movement_type) != DATALENGTH(TRIM(movement_type))
	OR movement_type LIKE '%  %';


-- List movement_type values with exact case to spot case variants
-- Expectation: One spelling per type
SELECT 
	TRIM(movement_type) COLLATE Latin1_General_CS_AS AS movement_type,
	COUNT(*) AS row_count
FROM bronze.sc_stock_movements
GROUP BY TRIM(movement_type) COLLATE Latin1_General_CS_AS
ORDER BY movement_type;


-- List movement_type values in capitals to spot short forms and other spelling variants
-- Expectation: Only RECEIPT, DISPATCH and ADJUSTMENT
SELECT 
	UPPER(TRIM(movement_type)) AS movement_type,
	COUNT(*) AS row_count
FROM bronze.sc_stock_movements
GROUP BY UPPER(TRIM(movement_type))
ORDER BY movement_type;


-- ---------------------------------------------------------------
-- Number: quantity
-- ---------------------------------------------------------------

-- Find missing values, extra spaces and zero quantities (negative is allowed, it means stock went down)
-- Expectation: No Results
SELECT *
FROM bronze.sc_stock_movements
WHERE quantity IS NULL
	OR quantity = ''
	OR DATALENGTH(quantity) != DATALENGTH(TRIM(quantity))
	OR TRY_CAST(quantity AS INT) = 0;


-- Find quantity values that cannot convert to a whole number
-- Expectation: No Results
SELECT 
	quantity,
	COUNT(*) AS row_count
FROM bronze.sc_stock_movements
WHERE TRY_CAST(TRIM(quantity) AS INT) IS NULL
GROUP BY quantity
ORDER BY row_count DESC;


-- ---------------------------------------------------------------
-- Date and time: movement_timestamp
-- ---------------------------------------------------------------

-- Find missing values and extra spaces in movement_timestamp
-- Expectation: No Results
SELECT *
FROM bronze.sc_stock_movements
WHERE movement_timestamp IS NULL
	OR movement_timestamp = ''
	OR DATALENGTH(movement_timestamp) != DATALENGTH(TRIM(movement_timestamp));


-- Find timestamps whose date part is not in yyyy-mm-dd format, grouped by length with one example each
-- Expectation: No Results
SELECT 
	LEN(movement_timestamp) AS value_length,
	COUNT(*) AS row_count,
	MIN(movement_timestamp) AS example_value
FROM bronze.sc_stock_movements
WHERE movement_timestamp NOT LIKE '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] %'
GROUP BY LEN(movement_timestamp);


-- Check whether slash dates in movement_timestamp are day first or month first
-- Expectation: One part never goes above 12, which shows the date order
SELECT
	COUNT(*) AS slash_rows,
	SUM(
		CASE 
			WHEN TRY_CAST(LEFT(movement_timestamp, 2) AS INT) > 12 THEN 1 
			ELSE 0 
		END) AS first_part_above_12,
	SUM(
		CASE 
			WHEN TRY_CAST(SUBSTRING(movement_timestamp, 4, 2) AS INT) > 12 THEN 1 
			ELSE 0 
		END) AS middle_part_above_12
FROM bronze.sc_stock_movements
WHERE movement_timestamp LIKE '[0-9][0-9]/[0-9][0-9]/[0-9][0-9][0-9][0-9] %';


-- Find time parts that are not a real time of day (the time is always the last 8 characters)
-- Expectation: No Results
SELECT 
	RIGHT(movement_timestamp, 8) AS time_part,
	COUNT(*) AS row_count
FROM bronze.sc_stock_movements
WHERE TRY_CAST(RIGHT(movement_timestamp, 8) AS TIME) IS NULL
GROUP BY RIGHT(movement_timestamp, 8);


-- ---------------------------------------------------------------
-- Reference: reference_id (soft link to customer_orders and supplier_deliveries)
-- ---------------------------------------------------------------

-- Find missing values and extra spaces in reference_id
-- Expectation: No Results
SELECT *
FROM bronze.sc_stock_movements
WHERE reference_id IS NULL OR 
	reference_id = '' OR 
	DATALENGTH(reference_id) != DATALENGTH(TRIM(reference_id));


-- List the reference prefixes with exact case
-- Expectation: Only SO-, PO-, DMG and CC-, in capitals
SELECT 
	LEFT(reference_id, 3) COLLATE Latin1_General_CS_AS AS prefix,
	COUNT(*) AS row_count
FROM bronze.sc_stock_movements
GROUP BY LEFT(reference_id, 3) COLLATE Latin1_General_CS_AS;


-- Check that each prefix always has the same length, with one example each
-- Expectation: One length per prefix
SELECT 
	LEN(reference_id) AS id_length,
	LEFT(reference_id, 3) AS prefix,
	COUNT(*) AS row_count,
	MIN(reference_id) AS example_value
FROM bronze.sc_stock_movements
GROUP BY LEN(reference_id),
	LEFT(reference_id, 3);



-- ---------------------------------------------------------------
-- Logic: rules between columns
-- ---------------------------------------------------------------

-- Check that each movement type has the right reference prefix (dispatch SO-, receipt PO-, adjustment DMG or CC-)
-- Expectation: No Results
SELECT 
	movement_id,
	movement_type,
	reference_id
FROM bronze.sc_stock_movements
WHERE (UPPER(TRIM(movement_type)) IN ('DISPATCH','DSP') AND 
	LEFT(reference_id, 3) <> 'SO-') OR 
	(UPPER(TRIM(movement_type)) IN ('RECEIPT','RCPT') AND 
	LEFT(reference_id, 3) <> 'PO-') OR
	(UPPER(TRIM(movement_type)) IN ('ADJUSTMENT', 'ADJ') AND 
	LEFT(reference_id, 3) NOT IN ('DMG', 'CC-'));


-- Check that the sign of quantity matches the movement (dispatch and damage go down, receipt goes up)
-- Expectation: No Results
SELECT 
	movement_id,
	movement_type,
	reference_id,
	quantity
FROM bronze.sc_stock_movements
WHERE (UPPER(TRIM(movement_type)) IN ('DISPATCH','DSP') AND 
	TRY_CAST(quantity AS INT) > 0) OR 
	(UPPER(TRIM(movement_type)) IN ('RECEIPT','RCPT') AND 
	TRY_CAST(quantity AS INT) < 0) OR 
	(LEFT(reference_id, 3) = 'DMG' AND 
	TRY_CAST(quantity AS INT) > 0);


-- Check that each order line and PO line has at most one stock movement
-- Expectation: No Results
SELECT 
	reference_id,
	COUNT(*) AS row_count
FROM bronze.sc_stock_movements
WHERE LEFT(reference_id, 3) IN ('SO-', 'PO-')
GROUP BY reference_id
HAVING COUNT(*) > 1;



-- ===============================================================
-- Quality checks: bronze.sc_warehouses
-- ===============================================================

-- ---------------------------------------------------------------
-- Key: warehouse_id
-- ---------------------------------------------------------------

-- Find duplicate warehouse_id values
-- Expectation: No Results
SELECT 
	warehouse_id,
	COUNT(*) AS row_count
FROM bronze.sc_warehouses
GROUP BY warehouse_id
HAVING COUNT(*) > 1;


-- Find missing values and extra spaces in warehouse_id
-- Expectation: No Results
SELECT * 
FROM bronze.sc_warehouses
WHERE warehouse_id IS NULL OR 
	warehouse_id = '' OR 
	DATALENGTH(warehouse_id) != DATALENGTH(TRIM(warehouse_id));


-- Check that every warehouse_id has the same length
-- Expectation: One length for all rows
SELECT 
	LEN(warehouse_id) AS id_length,
	COUNT(*) AS row_count
FROM bronze.sc_warehouses
GROUP BY LEN(warehouse_id);


-- List warehouse_id values with exact case to spot mixed formats
-- Expectation: One format for all values
SELECT 
	warehouse_id COLLATE Latin1_General_CS_AS AS warehouse_id,
	COUNT(*) AS row_count
FROM bronze.sc_warehouses
GROUP BY warehouse_id COLLATE Latin1_General_CS_AS;


-- ---------------------------------------------------------------
-- Text: warehouse_name
-- ---------------------------------------------------------------

-- Find missing values, extra spaces and double spaces in warehouse_name
-- Expectation: No Results
SELECT *
FROM bronze.sc_warehouses
WHERE warehouse_name IS NULL OR 
	warehouse_name = '' OR
	DATALENGTH(warehouse_name) != DATALENGTH(TRIM(warehouse_name)) OR
	TRIM(warehouse_name) LIKE '%  %';


-- Find warehouse names written all in capitals or all in lowercase
-- Expectation: No Results
SELECT warehouse_name
FROM bronze.sc_warehouses
WHERE TRIM(warehouse_name) = UPPER(TRIM(warehouse_name)) COLLATE Latin1_General_CS_AS
   OR TRIM(warehouse_name) = LOWER(TRIM(warehouse_name)) COLLATE Latin1_General_CS_AS;



-- ---------------------------------------------------------------
-- Categories: city, state, region
-- ---------------------------------------------------------------

-- Find missing values, extra spaces and double spaces in city
-- Expectation: No Results
SELECT *
FROM bronze.sc_warehouses
WHERE city IS NULL OR 
	city = '' OR 
	DATALENGTH(city) != DATALENGTH(TRIM(city)) OR 
	TRIM(city) LIKE '%  %';


-- List city values with exact case to spot case variants and old city names
-- Expectation: One spelling per city, using current city names
SELECT
	TRIM(city) COLLATE Latin1_General_CS_AS AS city,
	COUNT(*) AS row_count
FROM bronze.sc_warehouses
GROUP BY TRIM(city) COLLATE Latin1_General_CS_AS
ORDER BY city;


-- Find missing values, extra spaces and double spaces in state
-- Expectation: No Results
SELECT *
FROM bronze.sc_warehouses
WHERE state IS NULL OR 
	state = '' OR 
	DATALENGTH(state) != DATALENGTH(TRIM(state)) OR 
	TRIM(state) LIKE '%  %';


-- List state values with exact case to spot case variants and short forms
-- Expectation: One spelling per state
SELECT
	TRIM(state) COLLATE Latin1_General_CS_AS AS state,
	COUNT(*) AS row_count
FROM bronze.sc_warehouses
GROUP BY TRIM(state) COLLATE Latin1_General_CS_AS
ORDER BY state;


-- Find missing values, extra spaces and double spaces in region
-- Expectation: No Results
SELECT *
FROM bronze.sc_warehouses
WHERE region IS NULL OR 
	region = '' OR 
	DATALENGTH(region) != DATALENGTH(TRIM(region)) OR 
	TRIM(region) LIKE '%  %';


-- List region values with exact case to spot case variants
-- Expectation: One spelling per region
SELECT
	TRIM(region) COLLATE Latin1_General_CS_AS AS region,
	COUNT(*) AS row_count
FROM bronze.sc_warehouses
GROUP BY TRIM(region) COLLATE Latin1_General_CS_AS
ORDER BY region;


-- ---------------------------------------------------------------
-- Number: capacity_units
-- ---------------------------------------------------------------

-- Find missing values, extra spaces and capacities of zero or less
-- Expectation: No Results
SELECT *
FROM bronze.sc_warehouses
WHERE capacity_units IS NULL OR 
	capacity_units = '' OR 
	DATALENGTH(capacity_units) != DATALENGTH(TRIM(capacity_units)) OR 
	TRY_CAST(capacity_units AS INT) <= 0;


-- Find capacity_units values that cannot convert to a whole number
-- Expectation: No Results
SELECT 
	capacity_units,
	COUNT(*) AS row_count
FROM bronze.sc_warehouses
WHERE TRY_CAST(TRIM(capacity_units) AS INT) IS NULL
GROUP BY capacity_units;


-- ---------------------------------------------------------------
-- Logic: rules between columns
-- ---------------------------------------------------------------

-- Check that each warehouse name belongs to only one warehouse_id
-- Expectation: No Results
SELECT 
	TRIM(warehouse_name) AS warehouse_name,
	COUNT(DISTINCT warehouse_id) AS id_count
FROM bronze.sc_warehouses
GROUP BY TRIM(warehouse_name)
HAVING COUNT(DISTINCT warehouse_id) > 1;


-- Check that each city belongs to only one state
-- Expectation: No Results
SELECT 
	TRIM(city) AS city,
	COUNT(DISTINCT TRIM(state)) AS state_count
FROM bronze.sc_warehouses
GROUP BY TRIM(city)
HAVING COUNT(DISTINCT TRIM(state)) > 1;


-- Check that each state belongs to only one region
-- Expectation: No Results
SELECT 
	UPPER(TRIM(state)) AS state,
	COUNT(DISTINCT UPPER(TRIM(region))) AS region_count
FROM bronze.sc_warehouses
GROUP BY UPPER(TRIM(state))
HAVING COUNT(DISTINCT UPPER(TRIM(region))) > 1;


