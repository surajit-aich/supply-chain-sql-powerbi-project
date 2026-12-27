/*
===============================================================================
Stored Procedure: Load Bronze Layer (CSV files -> bronze tables)
===============================================================================
Script purpose:
    Loads the 8 raw CSV files into the bronze tables.
    For each table it empties the table, loads the file with BULK INSERT,
    and prints the rows loaded and the load time in milliseconds.
    Emptying the table first means running it again does not double the rows.
    It warns when a table loads zero rows and prints the total load time.
    If any load fails, it prints the error details and stops the run.

Load order (grouped by source system):
    Sales        sc_carriers, sc_customer_orders
    Purchasing   sc_products, sc_supplier_deliveries, sc_suppliers
    Warehouse    sc_stock_levels, sc_stock_movements, sc_warehouses

Parameters:
    None.

Run order:
    Run after init_database.sql and ddl_bronze.sql.

Note:
    The file paths point to my local project folder. Change them to your
    own folder before running.
    In the repository, stock_levels.csv is stored as stock_levels.zip
    because of its size. Unzip it into the datasets folder first.

Usage:
    EXEC bronze.load_bronze;
===============================================================================
*/


-- Switch to the supply_chain_dwh database so the procedure is created in the right place
USE supply_chain_dwh;
GO

-- Create the procedure, or update it if it already exists
CREATE OR ALTER PROCEDURE bronze.load_bronze 
AS
BEGIN
	-- Variables for the load time of each table, the whole run, and the rows loaded
	DECLARE @start_time DATETIME2;
	DECLARE @end_time DATETIME2;
	DECLARE @batch_start DATETIME2;
	DECLARE @batch_end DATETIME2;
	DECLARE @row_count INT;

	-- Run all loads inside TRY so any failure jumps to the CATCH block
	BEGIN TRY
		-- Record the start time of the whole run
		SET @batch_start = SYSDATETIME();

		PRINT '========================================================';
		PRINT 'Loading Bronze Layer';
		PRINT '========================================================';

		PRINT '--------------------------------------------------------';
		PRINT 'Loading Sales Tables';
		PRINT '--------------------------------------------------------';

		
		-- Load sc_carriers: empty the table, load carriers.csv, report rows and load time
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating Table: bronze.sc_carriers';
		TRUNCATE TABLE bronze.sc_carriers;
		PRINT '>> Inserting Data Into: bronze.sc_carriers';
		BULK INSERT bronze.sc_carriers
		FROM 'D:\Supply-Chain-SQL-PowerBI-Portfolio-Project\Project Meterials\supply_chain_raw_data\datasets\carriers.csv'
		WITH (
			FIRSTROW = 2,
			FORMAT = 'CSV',
			TABLOCK
		);
		SET @row_count = @@ROWCOUNT; -- Read straight after BULK INSERT, before the next statement resets it
		SET @end_time = SYSDATETIME();
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into bronze.sc_carriers';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR);
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';

	
		-- Load sc_customer_orders: empty the table, load customer_orders.csv, report rows and load time
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating Table: bronze.sc_customer_orders';
		TRUNCATE TABLE bronze.sc_customer_orders;
		PRINT '>> Inserting Data Into: bronze.sc_customer_orders';
		BULK INSERT bronze.sc_customer_orders
		FROM 'D:\Supply-Chain-SQL-PowerBI-Portfolio-Project\Project Meterials\supply_chain_raw_data\datasets\customer_orders.csv'
		WITH (
			FIRSTROW = 2,
			FORMAT = 'CSV',
			TABLOCK
		);
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into bronze.sc_customer_orders';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR);
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';



		PRINT '--------------------------------------------------------';
		PRINT 'Loading Purchasing Tables';
		PRINT '--------------------------------------------------------';
	
		-- Load sc_products: empty the table, load products.csv, report rows and load time
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating Table: bronze.sc_products';
		TRUNCATE TABLE bronze.sc_products;
		PRINT '>> Inserting Data Into: bronze.sc_products';
		BULK INSERT bronze.sc_products
		FROM 'D:\Supply-Chain-SQL-PowerBI-Portfolio-Project\Project Meterials\supply_chain_raw_data\datasets\products.csv'
		WITH (
			FIRSTROW = 2,
			FORMAT = 'CSV',
			TABLOCK
		);
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into bronze.sc_products';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR);
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';


		-- Load sc_supplier_deliveries: empty the table, load supplier_deliveries.csv, report rows and load time
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating Table: bronze.sc_supplier_deliveries';
		TRUNCATE TABLE bronze.sc_supplier_deliveries;
		PRINT '>> Inserting Data Into: bronze.sc_supplier_deliveries';
		BULK INSERT bronze.sc_supplier_deliveries
		FROM 'D:\Supply-Chain-SQL-PowerBI-Portfolio-Project\Project Meterials\supply_chain_raw_data\datasets\supplier_deliveries.csv'
		WITH (
			FIRSTROW = 2,
			FORMAT = 'CSV',
			TABLOCK
		);
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into bronze.sc_supplier_deliveries';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR);
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';



		-- Load sc_suppliers: empty the table, load suppliers.csv, report rows and load time
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating Table: bronze.sc_suppliers';
		TRUNCATE TABLE bronze.sc_suppliers;
		PRINT '>> Inserting Data Into: bronze.sc_suppliers';
		BULK INSERT bronze.sc_suppliers
		FROM 'D:\Supply-Chain-SQL-PowerBI-Portfolio-Project\Project Meterials\supply_chain_raw_data\datasets\suppliers.csv'
		WITH (
			FIRSTROW = 2,
			FORMAT = 'CSV',
			TABLOCK
		);
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into bronze.sc_suppliers';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR);
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';


	
		PRINT '--------------------------------------------------------';
		PRINT 'Loading Warehouse Tables';
		PRINT '--------------------------------------------------------';

		-- Load sc_stock_levels: empty the table, load stock_levels.csv, report rows and load time
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating Table: bronze.sc_stock_levels';
		TRUNCATE TABLE bronze.sc_stock_levels;
		PRINT '>> Inserting Data Into: bronze.sc_stock_levels';
		BULK INSERT bronze.sc_stock_levels
		FROM 'D:\Supply-Chain-SQL-PowerBI-Portfolio-Project\Project Meterials\supply_chain_raw_data\datasets\stock_levels.csv'
		WITH (
			FIRSTROW = 2,
			FORMAT = 'CSV',
			TABLOCK
		);
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into bronze.sc_stock_levels';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR);
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';


	
		-- Load sc_stock_movements: empty the table, load stock_movements.csv, report rows and load time
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating Table: bronze.sc_stock_movements';
		TRUNCATE TABLE bronze.sc_stock_movements;
		PRINT '>> Inserting Data Into: bronze.sc_stock_movements';
		BULK INSERT bronze.sc_stock_movements
		FROM 'D:\Supply-Chain-SQL-PowerBI-Portfolio-Project\Project Meterials\supply_chain_raw_data\datasets\stock_movements.csv'
		WITH (
			FIRSTROW = 2,
			FORMAT = 'CSV',
			TABLOCK
		);
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into bronze.sc_stock_movements';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR);
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';


		-- Load sc_warehouses: empty the table, load warehouses.csv, report rows and load time
		SET @start_time = SYSDATETIME();
		PRINT '>> Truncating Table: bronze.sc_warehouses';
		TRUNCATE TABLE bronze.sc_warehouses;
		PRINT '>> Inserting Data Into: bronze.sc_warehouses';
		BULK INSERT bronze.sc_warehouses
		FROM 'D:\Supply-Chain-SQL-PowerBI-Portfolio-Project\Project Meterials\supply_chain_raw_data\datasets\warehouses.csv'
		WITH (
			FIRSTROW = 2,
			FORMAT = 'CSV',
			TABLOCK
		);
		SET @row_count = @@ROWCOUNT;
		SET @end_time = SYSDATETIME();
		IF @row_count = 0
			PRINT '>> WARNING: No rows were loaded into bronze.sc_warehouses';
		PRINT '>> Rows Loaded: ' + CAST(@row_count AS NVARCHAR);
		PRINT '>> Load Duration: ' + CAST(DATEDIFF(MILLISECOND, @start_time, @end_time) AS NVARCHAR) + ' ms';
		PRINT '>> -------------';


		-- Record the end time of the whole run and print the total load time
		SET @batch_end = SYSDATETIME();
		PRINT '========================================================';
		PRINT 'Bronze Layer Load Completed';
		PRINT '>> Total Duration: ' + CAST(DATEDIFF(MILLISECOND, @batch_start, @batch_end) AS NVARCHAR) + ' ms';
		PRINT '========================================================';
	END TRY
	
	-- Print the error details, then re-raise the error so whatever ran the procedure knows the load failed
	BEGIN CATCH
		PRINT '========================================================';
		PRINT 'ERROR OCCURRED DURING LOADING BRONZE LAYER';
		PRINT '>> Error Message: ' + ERROR_MESSAGE();
		PRINT '>> Error Number: ' + CAST(ERROR_NUMBER() AS NVARCHAR);
		PRINT '>> Error State: ' + CAST(ERROR_STATE() AS NVARCHAR);
		PRINT '>> Error Severity: ' + CAST(ERROR_SEVERITY() AS NVARCHAR);
		PRINT '>> Error Line: ' + CAST(ERROR_LINE() AS NVARCHAR);
		PRINT '========================================================';
		THROW;
	END CATCH 
END



