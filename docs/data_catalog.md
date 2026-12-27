# Data Catalog: Gold Layer

The Gold layer is the business-ready part of the warehouse. It is built as views on top of the Silver tables and organised as a galaxy schema: five dimensions that describe the business, and four facts that record what happened. The facts link to the dimensions through surrogate keys. The [data model diagram](data_model.png) shows how the views connect.

This catalog lists every Gold view and every column, with its data type and what it means.

## How to read the columns

- Columns ending in `_key` are surrogate keys. Each dimension numbers its own rows, and the facts use these numbers to link to the dimensions.
- Columns ending in `_id` are the codes from the source system, such as P0001 for a product.
- Columns ending in `_flag` hold 1 for yes, 0 for no, and are empty when there is nothing to judge yet.
- All money is in rupees. Cost means the purchase price only, because the data has no inward freight or duties.

## Dimensions

### gold.dim_product

One row per product, with its category, main supplier, prices and stock rules.

| Column | Data type | Description |
|---|---|---|
| product_key | BIGINT | Surrogate key for the product, used by the facts to link to this view |
| product_id | VARCHAR(10) | Product code from the source system, for example P0001 |
| product_name | VARCHAR(100) | Name of the product, for example Rice Bran Oil Classic 1 L |
| category | VARCHAR(100) | One of the 5 product categories, for example GROCERY & STAPLES |
| sub_category | VARCHAR(100) | Product group inside the category, for example EDIBLE OIL |
| primary_supplier_id | VARCHAR(10) | Code of the supplier that normally supplies this product |
| primary_supplier_name | VARCHAR(100) | Name of that supplier |
| cost_price | DECIMAL(10,2) | Purchase cost of one unit |
| list_price | DECIMAL(10,2) | Selling price of one unit before any discount |
| annual_holding_cost_rate | DECIMAL(5,4) | Yearly cost of keeping one unit in stock, as a share of its cost price (0.20 means 20 percent a year) |
| reorder_point | INT | Stock level at which a new purchase order is raised. The same at every warehouse |
| safety_stock | INT | Buffer stock kept for delays, included in the reorder point |
| standard_lead_time_days | INT | Usual number of days from raising a purchase order to receiving the goods |

### gold.dim_warehouse

One row per warehouse, with its location and storage capacity.

| Column | Data type | Description |
|---|---|---|
| warehouse_key | BIGINT | Surrogate key for the warehouse, used by the facts to link to this view |
| warehouse_id | VARCHAR(10) | Warehouse code from the source system, for example WH01 |
| warehouse_name | VARCHAR(100) | Name of the warehouse, for example Mumbai Hub |
| warehouse_region | VARCHAR(100) | Sales region the warehouse sits in: NORTH, SOUTH, EAST, WEST or CENTRAL |
| warehouse_state | VARCHAR(100) | State the warehouse is in |
| warehouse_city | VARCHAR(100) | City the warehouse is in |
| capacity_units | INT | Most units the warehouse can hold at one time, across all products |

### gold.dim_supplier

One row per supplier, with its location and order contact email.

| Column | Data type | Description |
|---|---|---|
| supplier_key | BIGINT | Surrogate key for the supplier, used by the facts to link to this view |
| supplier_id | VARCHAR(10) | Supplier code from the source system, for example SUP001 |
| supplier_name | VARCHAR(100) | Name of the supplier company |
| supplier_state | VARCHAR(100) | State the supplier is based in |
| supplier_city | VARCHAR(100) | City the supplier is based in |
| contact_email | VARCHAR(100) | Email address for purchase orders, in lowercase |

### gold.dim_carrier

One row per transport company, with its transport mode and on-time target.

| Column | Data type | Description |
|---|---|---|
| carrier_key | BIGINT | Surrogate key for the carrier, used by the facts to link to this view |
| carrier_id | VARCHAR(10) | Carrier code from the source system, for example CR01 |
| carrier_name | VARCHAR(100) | Name of the transport company |
| transport_mode | VARCHAR(100) | How the carrier moves goods: Road, Air or Rail |
| on_time_target | DECIMAL(4,2) | Share of deliveries the carrier promised to make on time (0.95 means 95 percent) |

### gold.dim_region

One row per customer delivery city, with its state and sales region. Built from the order lines, since the source has no separate city table.

| Column | Data type | Description |
|---|---|---|
| region_key | BIGINT | Surrogate key for the city, used by the facts to link to this view |
| customer_city | VARCHAR(100) | City the order is delivered to, using the current city name, for example BENGALURU |
| customer_region | VARCHAR(100) | Sales region of the city: NORTH, SOUTH, EAST, WEST or CENTRAL |
| customer_state | VARCHAR(100) | State the city is in |

## Facts

### gold.fact_order_lines

One row per product in one customer order (order_id + order_line_no). Each row follows one order line from order to delivery, including cancelled lines and lines still in transit.

| Column | Data type | Description |
|---|---|---|
| order_id | VARCHAR(10) | Sales order number, for example SO-000001. One order can have several lines |
| order_line_no | INT | Line number inside the order |
| product_key | BIGINT | Links to gold.dim_product |
| warehouse_key | BIGINT | Links to gold.dim_warehouse, the warehouse that sends the line |
| carrier_key | BIGINT | Links to gold.dim_carrier, the transport company booked for the line |
| region_key | BIGINT | Links to gold.dim_region, the city the line is delivered to |
| customer_id | VARCHAR(10) | Customer code. UNKNOWN when the code is missing in the source |
| order_date | DATE | Date the customer placed the order |
| promised_delivery_date | DATE | Delivery date promised to the customer |
| ship_date | DATE | Date the line left the warehouse. Empty when the line was cancelled |
| delivered_date | DATE | Date the customer received the goods. Empty when cancelled or still in transit |
| ordered_qty | INT | Units the customer ordered |
| delivered_qty | INT | Units the customer received. 0 when cancelled, empty while in transit |
| unit_price | DECIMAL(10,2) | Price of one unit on this order, before discount |
| discount_rate | DECIMAL(5,4) | Discount on the line as a fraction (0.05 means 5 percent) |
| freight_cost | DECIMAL(10,2) | Transport cost of the line. 0 when cancelled |
| delivery_delay_days | INT | Days between the promised and the delivered date. Positive is late, negative is early, empty when not delivered |
| on_time_flag | INT | 1 when delivered on or before the promised date, 0 when late, empty when not delivered |
| in_full_flag | INT | 1 when every ordered unit was delivered, 0 when short or cancelled, empty while in transit |
| otif_flag | INT | 1 when the line was both on time and in full, 0 otherwise, empty while in transit |
| net_sales | DECIMAL(28,6) | What the customer paid for the delivered units, after discount. 0 when cancelled, empty while in transit |
| lost_sales | DECIMAL(28,6) | Value of the ordered units that were never delivered, after discount. Empty while in transit |
| order_status | VARCHAR(100) | DELIVERED, PARTIALLY DELIVERED, CANCELLED or IN TRANSIT |

### gold.fact_inventory_daily

One row per product, per warehouse, per day: the closing stock of that day. Stock figures are closing balances, so they are never added across days.

| Column | Data type | Description |
|---|---|---|
| stock_date | DATE | Day of the stock count |
| warehouse_key | BIGINT | Links to gold.dim_warehouse |
| product_key | BIGINT | Links to gold.dim_product |
| on_hand_qty | INT | Units in stock at the end of the day |
| stockout_flag | INT | 1 when the product had no stock at that warehouse on that day, 0 otherwise |
| stock_value_at_cost | DECIMAL(21,2) | Money held in stock at the end of the day, valued at purchase cost |
| daily_holding_cost | DECIMAL(31,10) | Cost of keeping that stock for one day (stock value × yearly holding rate ÷ 365). Unlike stock, this can be added across days |

### gold.fact_purchase_order_lines

One row per product in one purchase order (po_id + po_line_no). Includes open and cancelled lines. The supplier result columns cover received lines only.

| Column | Data type | Description |
|---|---|---|
| po_id | VARCHAR(10) | Purchase order number, for example PO-000001 |
| po_line_no | INT | Line number inside the purchase order |
| supplier_key | BIGINT | Links to gold.dim_supplier |
| warehouse_key | BIGINT | Links to gold.dim_warehouse, the warehouse the goods go to |
| product_key | BIGINT | Links to gold.dim_product |
| po_date | DATE | Date the purchase order was raised |
| promised_delivery_date | DATE | Arrival date the supplier promised |
| received_date | DATE | Date the goods arrived. Empty for open and cancelled lines |
| ordered_qty | INT | Units ordered from the supplier |
| received_qty | INT | Units that arrived, including rejected units. Empty for open and cancelled lines |
| rejected_qty | INT | Units refused at the quality check and sent back. They never enter stock. Empty for open and cancelled lines |
| unit_cost | DECIMAL(10,2) | Purchase cost of one unit on this purchase order |
| supplier_delay_days | INT | Days between the promised and the received date. Positive is late, negative is early, empty when not received |
| actual_lead_time_days | INT | Days from raising the purchase order to receiving the goods. Empty when not received |
| supplier_on_time_flag | INT | 1 when received on or before the promised date, 0 when late, empty when not received |
| supplier_in_full_flag | INT | 1 when the good units (received minus rejected) match the ordered units, 0 when short, empty when not received |
| po_status | VARCHAR(100) | RECEIVED, PARTIALLY RECEIVED, OPEN or CANCELLED |

### gold.fact_stock_movements

One row per stock movement: goods in, goods out, or a stock adjustment. Receipts and dispatches repeat events already in the purchase and order facts, so their totals are never added together with those facts.

| Column | Data type | Description |
|---|---|---|
| movement_id | VARCHAR(10) | Movement code, for example MV-0000001 |
| warehouse_key | BIGINT | Links to gold.dim_warehouse |
| product_key | BIGINT | Links to gold.dim_product |
| movement_datetime | DATETIME | Date and time the stock changed |
| movement_date | DATE | Date part of movement_datetime, used for daily totals |
| movement_type | VARCHAR(100) | RECEIPT (goods in from a supplier), DISPATCH (goods out to a customer) or ADJUSTMENT (damage write-off or stock count correction) |
| adjustment_reason | VARCHAR(16) | DAMAGE or COUNT CORRECTION for adjustments. Empty for receipts and dispatches |
| source_document | VARCHAR(15) | Document behind the movement: the order line for a dispatch (SO-), the purchase order line for a receipt (PO-), or a damage (DMG) or count correction (CC-) note |
| movement_qty | INT | Units moved. Positive when stock goes up, negative when it goes down |
| movement_value_at_cost | DECIMAL(21,2) | Value of the movement at purchase cost, with the same sign as movement_qty |
