/*
===============================================================================
DDL Script: Create Silver Tables
===============================================================================
Script purpose:
    This script creates the tables in the silver schema. Each bronze table has
    a matching silver table with the same name and columns, but here every
    column has its proper data type (text, whole number, decimal, date, or date
    and time) instead of raw text.

    Each table also gets one audit column, dwh_create_date, which records when
    the row was loaded.

    If a table already exists, it is dropped and created again, so the script
    can be run any number of times.

Design notes:
    - Data types follow the data dictionary.
    - ID and code columns are text, never numbers, because they hold letters.
    - No primary or foreign key constraints are set here. The keys and the
      links between tables are tested in quality_checks_silver.sql instead.

Tables:
    carriers, customer_orders, products, supplier_deliveries, suppliers,
    stock_levels, stock_movements, warehouses

Warning:
    Running this script drops the silver tables and deletes all data in them.
    Run silver.load_silver afterwards to load the data again.

Usage:
    Run once the database and schemas exist, and before silver.load_silver.
===============================================================================
*/


-- Switch to the supply_chain_dwh database so the tables are created in the right place
USE supply_chain_dwh;
GO


-- Drop and recreate the carriers table: cleaned carrier master from bronze.sc_carriers
IF OBJECT_ID('silver.sc_carriers','U') IS NOT NULL
	DROP TABLE silver.sc_carriers;

CREATE TABLE silver.sc_carriers (
	carrier_id VARCHAR(10),
	carrier_name VARCHAR(100),
	transport_mode VARCHAR(100),
	sla_on_time_target DECIMAL(4,2),
	dwh_create_date DATETIME DEFAULT GETDATE()
);
GO


-- Drop and recreate the customer orders table: cleaned order lines from bronze.sc_customer_orders
IF OBJECT_ID('silver.sc_customer_orders','U') IS NOT NULL
	DROP TABLE silver.sc_customer_orders;

CREATE TABLE silver.sc_customer_orders (
	order_id VARCHAR(10),
	order_line_no INT,
	order_date DATE,
	customer_id VARCHAR(10),
	customer_city VARCHAR(100),
	customer_state VARCHAR(100),
	region VARCHAR(100),
	warehouse_id VARCHAR(10),
	product_id VARCHAR(10),
	ordered_qty INT,
	unit_price DECIMAL(10,2),
	discount DECIMAL(5,4),
	promised_date DATE,
	ship_date DATE,
	delivered_date DATE,
	delivered_qty INT,
	carrier_id VARCHAR(10),
	freight_cost DECIMAL(10,2),
	order_status VARCHAR(100),
	dwh_create_date DATETIME DEFAULT GETDATE()
);
GO


-- Drop and recreate the products table: cleaned product master from bronze.sc_products
IF OBJECT_ID('silver.sc_products','U') IS NOT NULL
	DROP TABLE silver.sc_products;

CREATE TABLE silver.sc_products (
	product_id VARCHAR(10),
	product_name VARCHAR(100),
	category VARCHAR(100),
	sub_category VARCHAR(100),
	unit_cost DECIMAL(10,2),
	unit_price DECIMAL(10,2),
	reorder_point INT,
	safety_stock INT,
	standard_lead_time_days INT,
	primary_supplier_id VARCHAR(10),
	holding_cost_rate DECIMAL(5,4),
	dwh_create_date DATETIME DEFAULT GETDATE()
);
GO


-- Drop and recreate the supplier deliveries table: cleaned purchase order lines from bronze.sc_supplier_deliveries
IF OBJECT_ID('silver.sc_supplier_deliveries','U') IS NOT NULL
	DROP TABLE silver.sc_supplier_deliveries;

CREATE TABLE silver.sc_supplier_deliveries (
	po_id VARCHAR(10),
	po_line_no INT,
	po_date DATE,
	supplier_id VARCHAR(10),
	warehouse_id VARCHAR(10),
	product_id VARCHAR(10),
	ordered_qty INT,
	unit_cost DECIMAL(10,2),
	promised_date DATE,
	received_date DATE,
	received_qty INT,
	rejected_qty INT,
	po_status VARCHAR(100),
	dwh_create_date DATETIME DEFAULT GETDATE()
);
GO


-- Drop and recreate the suppliers table: cleaned supplier master from bronze.sc_suppliers
IF OBJECT_ID('silver.sc_suppliers','U') IS NOT NULL
	DROP TABLE silver.sc_suppliers;

CREATE TABLE silver.sc_suppliers (
	supplier_id VARCHAR(10),
	supplier_name VARCHAR(100),
	city VARCHAR(100),
	state VARCHAR(100),
	contact_email VARCHAR(100),
	phone VARCHAR(100),
	dwh_create_date DATETIME DEFAULT GETDATE()
);
GO



-- Drop and recreate the stock levels table: cleaned daily stock snapshot from bronze.sc_stock_levels
IF OBJECT_ID('silver.sc_stock_levels','U') IS NOT NULL
	DROP TABLE silver.sc_stock_levels;

CREATE TABLE silver.sc_stock_levels (
	snapshot_date DATE,
	warehouse_id VARCHAR(10),
	product_id VARCHAR(10),
	on_hand_qty INT,
	dwh_create_date DATETIME DEFAULT GETDATE()
);
GO


-- Drop and recreate the stock movements table: cleaned stock in and out log from bronze.sc_stock_movements
IF OBJECT_ID('silver.sc_stock_movements','U') IS NOT NULL
	DROP TABLE silver.sc_stock_movements;

CREATE TABLE silver.sc_stock_movements (
	movement_id VARCHAR(10),
	movement_timestamp DATETIME,
	movement_type VARCHAR(100),
	warehouse_id VARCHAR(10),
	product_id VARCHAR(10),
	quantity INT,
	reference_id VARCHAR(15),
	dwh_create_date DATETIME DEFAULT GETDATE()
);
GO


-- Drop and recreate the warehouses table: cleaned warehouse master from bronze.sc_warehouses
IF OBJECT_ID('silver.sc_warehouses','U') IS NOT NULL
	DROP TABLE silver.sc_warehouses;

CREATE TABLE silver.sc_warehouses (
	warehouse_id VARCHAR(10),
	warehouse_name VARCHAR(100),
	city VARCHAR(100),
	state VARCHAR(100),
	region VARCHAR(100),
	capacity_units INT,
	dwh_create_date DATETIME DEFAULT GETDATE()
);
GO
