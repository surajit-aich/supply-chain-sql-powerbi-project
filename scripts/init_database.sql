/*
===============================================================================
Create Database and Schemas
===============================================================================
Script purpose:
    Creates the supply_chain_dwh database and its three schemas:
    bronze, silver and gold.
      bronze : raw data loaded as is from the CSV files
      silver : cleaned and standardised data
      gold   : galaxy schema views used by Power BI

Run order:
    Run this script first, before any Bronze, Silver or Gold script.

Note:
    Safe to run again. It creates only what is missing and does not
    delete anything.
===============================================================================
*/

-- =============================================================================
-- Create the database
-- =============================================================================

-- Switch to master, because creating a database is a server-level task
USE master;
GO

-- Create the supply_chain_dwh database only if it does not exist yet
IF NOT EXISTS (SELECT * FROM sys.databases WHERE name = 'supply_chain_dwh')
BEGIN	
	CREATE DATABASE supply_chain_dwh;
	PRINT 'Database supply_chain_dwh created successfully';
END 
ELSE 
	PRINT 'Database supply_chain_dwh already exists. Skipping creation';
GO

-- Switch to the new database so the next steps run inside it
USE supply_chain_dwh;
GO


-- =============================================================================
-- Create the schemas
-- =============================================================================

-- EXEC is used because CREATE SCHEMA must be the first statement in its batch

-- Create the bronze schema for raw data loaded as is from the CSV files
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'bronze')
	EXEC('CREATE SCHEMA bronze');
GO

-- Create the silver schema for cleaned and standardised data
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'silver')
	EXEC('CREATE SCHEMA silver');
GO

-- Create the gold schema for the galaxy schema views used by Power BI
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'gold')
	EXEC('CREATE SCHEMA gold');
GO


