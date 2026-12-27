/*
===============================================================================
DDL Script: Create Bronze Tables
===============================================================================
Script purpose:
    Creates the 8 tables in the bronze schema, one for each raw CSV file.
    Each table matches its file column for column, and every column is
    NVARCHAR(255) so the raw data loads exactly as it is.
    Data types are set in the Silver layer.

Tables created (schema: bronze):
    sc_carriers                 from carriers.csv
    sc_customer_orders          from customer_orders.csv
    sc_products                 from products.csv
    sc_stock_levels             from stock_levels.csv
    sc_stock_movements          from stock_movements.csv
    sc_supplier_deliveries      from supplier_deliveries.csv
    sc_suppliers                from suppliers.csv
    sc_warehouses               from warehouses.csv

Naming:
    Table names use the prefix sc_ (supply chain).

Run order:
    Run after init_database.sql and before loading data with
    bronze.load_bronze.

Note:
    Each table is dropped and recreated so any change to its structure
    is applied. Running this script deletes all data in the Bronze tables.
    Reload the data with bronze.load_bronze.
===============================================================================
*/



-- Switch to the supply_chain_dwh database so the tables are created in the right place
USE supply_chain_dwh;
GO

-- Drop and recreate the carriers table: raw carrier master from carriers.csv
IF OBJECT_ID('bronze.sc_carriers','U') IS NOT NULL
	DROP TABLE bronze.sc_carriers;

CREATE TABLE bronze.sc_carriers (
	carrier_id NVARCHAR(255),
	carrier_name NVARCHAR(255),
	transport_mode NVARCHAR(255),
	sla_on_time_target NVARCHAR(255)
);
GO


-- Drop and recreate the customer orders table: raw order lines from customer_orders.csv
IF OBJECT_ID('bronze.sc_customer_orders','U') IS NOT NULL
	DROP TABLE bronze.sc_customer_orders;

CREATE TABLE bronze.sc_customer_orders (
	order_id NVARCHAR(255),
	order_line_no NVARCHAR(255),
	order_date NVARCHAR(255),
	customer_id NVARCHAR(255),
	customer_city NVARCHAR(255),
	customer_state NVARCHAR(255),
	region NVARCHAR(255),
	warehouse_id NVARCHAR(255),
	product_id NVARCHAR(255),
	ordered_qty NVARCHAR(255),
	unit_price NVARCHAR(255),
	discount NVARCHAR(255),
	promised_date NVARCHAR(255),
	ship_date NVARCHAR(255),
	delivered_date NVARCHAR(255),
	delivered_qty NVARCHAR(255),
	carrier_id NVARCHAR(255),
	freight_cost NVARCHAR(255),
	order_status NVARCHAR(255)
);
GO

-- Drop and recreate the products table: raw product master from products.csv
IF OBJECT_ID('bronze.sc_products','U') IS NOT NULL
	DROP TABLE bronze.sc_products;

CREATE TABLE bronze.sc_products (
	product_id NVARCHAR(255),
	product_name NVARCHAR(255),
	category NVARCHAR(255),
	sub_category NVARCHAR(255),
	unit_cost NVARCHAR(255),
	unit_price NVARCHAR(255),
	reorder_point NVARCHAR(255),
	safety_stock NVARCHAR(255),
	standard_lead_time_days NVARCHAR(255),
	primary_supplier_id NVARCHAR(255),
	holding_cost_rate NVARCHAR(255)
);
GO


-- Drop and recreate the stock levels table: raw daily stock snapshot from stock_levels.csv
IF OBJECT_ID('bronze.sc_stock_levels','U') IS NOT NULL
	DROP TABLE bronze.sc_stock_levels;

CREATE TABLE bronze.sc_stock_levels (
	snapshot_date NVARCHAR(255),
	warehouse_id NVARCHAR(255),
	product_id NVARCHAR(255),
	on_hand_qty NVARCHAR(255)
);
GO

-- Drop and recreate the stock movements table: raw stock in and out log from stock_movements.csv
IF OBJECT_ID('bronze.sc_stock_movements','U') IS NOT NULL
	DROP TABLE bronze.sc_stock_movements;

CREATE TABLE bronze.sc_stock_movements (
	movement_id NVARCHAR(255),
	movement_timestamp NVARCHAR(255),
	movement_type NVARCHAR(255),
	warehouse_id NVARCHAR(255),
	product_id NVARCHAR(255),
	quantity NVARCHAR(255),
	reference_id NVARCHAR(255)
);
GO


-- Drop and recreate the supplier deliveries table: raw purchase order lines from supplier_deliveries.csv
IF OBJECT_ID('bronze.sc_supplier_deliveries','U') IS NOT NULL
	DROP TABLE bronze.sc_supplier_deliveries;

CREATE TABLE bronze.sc_supplier_deliveries (
	po_id NVARCHAR(255),
	po_line_no NVARCHAR(255),
	po_date NVARCHAR(255),
	supplier_id NVARCHAR(255),
	warehouse_id NVARCHAR(255),
	product_id NVARCHAR(255),
	ordered_qty NVARCHAR(255),
	unit_cost NVARCHAR(255),
	promised_date NVARCHAR(255),
	received_date NVARCHAR(255),
	received_qty NVARCHAR(255),
	rejected_qty NVARCHAR(255),
	po_status NVARCHAR(255)
);
GO


-- Drop and recreate the suppliers table: raw supplier master from suppliers.csv
IF OBJECT_ID('bronze.sc_suppliers','U') IS NOT NULL
	DROP TABLE bronze.sc_suppliers;

CREATE TABLE bronze.sc_suppliers (
	supplier_id NVARCHAR(255),
	supplier_name NVARCHAR(255),
	city NVARCHAR(255),
	state NVARCHAR(255),
	contact_email NVARCHAR(255),
	phone NVARCHAR(255)
);
GO


-- Drop and recreate the warehouses table: raw warehouse master from warehouses.csv
IF OBJECT_ID('bronze.sc_warehouses','U') IS NOT NULL
	DROP TABLE bronze.sc_warehouses;

CREATE TABLE bronze.sc_warehouses (
	warehouse_id NVARCHAR(255),
	warehouse_name NVARCHAR(255),
	city NVARCHAR(255),
	state NVARCHAR(255),
	region NVARCHAR(255),
	capacity_units NVARCHAR(255)
);
GO

