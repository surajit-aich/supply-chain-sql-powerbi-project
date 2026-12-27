# Supply Chain Analytics

A SQL Server project on supply chain data. I built a three-layer data warehouse (Bronze, Silver, Gold) from 8 raw CSV files for a fictional Indian wholesale distributor, cleaned about 2.1 million rows, and turned them into a model that can answer management's questions about deliveries, stock and suppliers.

> The company is fictional and the data is simulated.

**Contents:** [The Business Problem](#the-business-problem) · [Project at a Glance](#project-at-a-glance) · [What This Project Shows](#what-this-project-shows) · [The Dataset](#the-dataset) · [How I Built the Warehouse](#how-i-built-the-warehouse) · [How to Run](#how-to-run) · [Repository Structure](#repository-structure) · [Tools](#tools) · [About Me](#about-me)

---

## The Business Problem

The company buys everyday goods from suppliers, stores them in 8 warehouses across India and sells them to shops and businesses. It is growing, but management keeps hearing complaints. Orders arrive late or incomplete, some warehouses run out of products while others hold too much, cash is tied up in stock, and nobody has measured which suppliers and transporters let them down. Management can see the symptoms but not the causes.

At the end of the project, management should be able to say:

> "Now we know our delivery failures come mostly from X, our stockouts are caused by Y at these hubs, these suppliers cost us ₹Z in lost sales, and here are the 3 things we will fix first."

The data warehouse is the first step: one clean source of data that everyone can trust when looking for X, Y and Z. The full brief, with the people asking and how success is measured, is in [docs/business_brief.md](docs/business_brief.md).

---

## Project at a Glance

| | |
|---|---|
| Status | Data warehouse completed. Analysis and the Power BI dashboard are the next phase |
| Source files | 8 CSV files from 3 systems: sales, purchasing and warehouse |
| Raw rows | About 2.1 million |
| Period | January 2024 to December 2025 |
| Products | 300 in 5 categories |
| Customers | About 2,000 shops and businesses in 63 cities |
| Suppliers, warehouses, transporters | 40, 8 and 5 |
| Duplicate rows removed | 1,745 |
| Missing stock rows rebuilt | 1,200 |
| Gold model | Galaxy schema: 4 facts and 5 dimensions, with dim_product and dim_warehouse shared by all 4 facts |
| Quality checks | 65 on Silver and Gold, all passing |

---

## What This Project Shows

- A three-layer warehouse in SQL Server, with load procedures that report row counts and load times, warn when a table loads no rows, and stop with full error details if something fails
- About 2.1 million raw rows cleaned, with every problem and fix written down in a data quality log
- Four missing warehouse-days of stock rebuilt from the stock movements, and a daily stock balance check that proves the stock agrees with the movements for every product, warehouse and day
- A galaxy schema in the Gold layer, where the facts meet only through shared dimensions
- Business rules such as on time in full, lost sales and holding cost worked out once in SQL, so every report uses the same logic

---

## The Dataset

| File | Source system | One row holds | Raw rows |
|---|---|---|---|
| carriers.csv | Sales | One transport company | 5 |
| customer_orders.csv | Sales | One product in one customer order | 151,500 |
| products.csv | Purchasing | One product | 304 |
| supplier_deliveries.csv | Purchasing | One product in one purchase order | 24,027 |
| suppliers.csv | Purchasing | One supplier | 43 |
| stock_levels.csv | Warehouse | Closing stock of one product at one warehouse on one day | 1,753,200 |
| stock_movements.csv | Warehouse | One change in stock: goods in, goods out or an adjustment | 179,307 |
| warehouses.csv | Warehouse | One warehouse | 8 |

The files are in the [datasets](datasets) folder, and [data_dictionary.csv](datasets/data_dictionary.csv) explains every column. stock_levels.csv is stored as stock_levels.zip because it is larger than the 25 MB limit for uploads through the GitHub website.

---

## How I Built the Warehouse

### Data Architecture

![Data Architecture](docs/data_architecture.png)

- **Bronze** holds the raw files exactly as they arrived: one table per file, every column stored as text. Nothing is cleaned here, so the original data is always there to go back to.
- **Silver** holds the cleaned data with proper data types. Duplicates are removed, formats are fixed and the missing stock days are rebuilt. Bronze and Silver are loaded by stored procedures (bronze.load_bronze and silver.load_silver) that empty each table and load it again, so they can be run any number of times. silver.load_silver rebuilds the whole Silver layer in about 42 seconds on my machine.
- **Gold** is a set of views on top of Silver. Views store no data, so Gold always shows the latest Silver data and needs no load of its own.

### Data Flow

![Data Flow](docs/data_flow.png)

Each file moves through the three layers in its own lane. Two steps use another table: missing product costs are filled from the purchase orders, and missing stock days are rebuilt from the stock movements.

### Data Integration

![Data Integration](docs/data_integration.png)

This shows how the eight source tables link through their keys. Stock movements also point back to the order line or purchase order line behind each dispatch and receipt.

### Data Cleaning

I checked the Bronze tables one table and one column at a time. The main problems were:

- Duplicate rows: 1,500 order lines, 238 purchase order lines, 4 products and 3 suppliers appeared twice
- Three date styles mixed in the same columns: yyyy-mm-dd, dd/mm/yyyy and dd-Mon-yyyy
- Codes in different formats, for example product codes written as P0001, p0001, P1 and p1
- Carrier names typed where carrier codes should be
- Text inside number columns: Rs. before prices, % signs on discounts and targets, and the word Units after warehouse capacity
- Old city names such as Bangalore, Gurgaon and Mysore
- 140 delivered order lines with an extra zero typed in the ordered quantity, found by comparing it with the delivered quantity
- 166 negative stock counts that turned out to be sign typos

I removed only duplicate rows. Every other problem was fixed in place, and anything that could not be recovered, like the 457 order lines with no customer code, was left empty instead of guessed. Every problem, its fix and the reason for it are listed in [docs/data_quality_log.md](docs/data_quality_log.md).

### Data Model

![Data Model](docs/data_model.png)

The Gold layer is a galaxy schema: four facts that all share dim_product and dim_warehouse. dim_carrier and dim_region link only to fact_order_lines, and dim_supplier only to fact_purchase_order_lines. The facts never join each other directly. They meet only through the shared dimensions.

| Dimension | One row per |
|---|---|
| dim_product | Product, with its category, main supplier, prices and stock rules |
| dim_warehouse | Warehouse, with its location and capacity |
| dim_supplier | Supplier |
| dim_carrier | Transport company |
| dim_region | Customer delivery city, with its state and sales region |

| Fact | One row per |
|---|---|
| fact_order_lines | Product in one customer order |
| fact_inventory_daily | Product at one warehouse on one day (closing stock) |
| fact_purchase_order_lines | Product in one purchase order |
| fact_stock_movements | Stock movement |

The facts also carry columns worked out in SQL, such as delivery delay in days, on-time and in-full flags, net sales, lost sales, stock value and daily holding cost. Every column of every view is described in [docs/data_catalog.md](docs/data_catalog.md).

### Quality Checks

The three scripts in the [tests](tests) folder check each layer:

| Script | What it does |
|---|---|
| quality_checks_bronze.sql | Finds the problems in the raw data, one table and one column at a time. Its results decided the fixes in Silver |
| quality_checks_silver.sql | 52 checks that prove the fixes worked: 30 on single tables and 22 between tables, ending with the daily stock balance |
| quality_checks_gold.sql | 13 checks that prove the views join correctly: one row per code in each dimension, no fact row without its dimensions, and the same row count as Silver |

Every query has an expectation line above it, so anyone can run it and see whether the result is clean.

---

## How to Run

1. Install SQL Server and SQL Server Management Studio.
2. Download this repository and unzip datasets/stock_levels.zip into the datasets folder.
3. Open scripts/bronze/proc_load_bronze.sql and change the file paths to the folder where you saved the datasets. SQL Server reads the files directly, so the folder must be on the computer where SQL Server runs.
4. Run the scripts in this order:

| Step | Script | What it does |
|---|---|---|
| 1 | scripts/init_database.sql | Creates the database and the bronze, silver and gold schemas |
| 2 | scripts/bronze/ddl_bronze.sql | Creates the Bronze tables |
| 3 | scripts/bronze/proc_load_bronze.sql | Creates the Bronze load procedure. Then run `EXEC bronze.load_bronze;` |
| 4 | scripts/silver/ddl_silver.sql | Creates the Silver tables |
| 5 | scripts/silver/proc_load_silver.sql | Creates the Silver load procedure. Then run `EXEC silver.load_silver;` |
| 6 | scripts/gold/ddl_gold.sql | Creates the Gold views |
| 7 | tests | Run each check script after the layer it checks |

---

## Repository Structure

```
supply-chain-sql-powerbi-project/
├── datasets/     Raw CSV files, the data dictionary and the expected row counts
├── docs/         Diagrams, business brief, data catalog and data quality log
├── scripts/      Database setup and the Bronze, Silver and Gold scripts
│   ├── bronze/
│   ├── silver/
│   └── gold/
├── tests/        Quality check scripts for each layer
├── LICENSE
└── README.md
```

---

## Tools

- SQL Server and SQL Server Management Studio for the warehouse
- draw.io for the diagrams
- GitHub to host the project

---

## About Me

I worked as an accountant from April 2024 to October 2025 and I am now doing an MBA. I am building portfolio projects in SQL Server and Power BI as I work towards a data scientist role.

LinkedIn: [Surajit Aich](https://www.linkedin.com/in/surajit-aich-a25651229/)
