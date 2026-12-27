# Data Quality Log

The raw files for this project arrived with many quality problems: duplicate rows, mixed date styles, codes in several formats, text where numbers should be, and missing values. The data is simulated for a fictional company. This log lists every problem I found in the Bronze tables, how I fixed it in Silver, and why the fix matters.

The checks that found each problem are in [tests/quality_checks_bronze.sql](../tests/quality_checks_bronze.sql). The checks that prove each fix worked are in [tests/quality_checks_silver.sql](../tests/quality_checks_silver.sql).

## Cleaning rules I followed

- Only duplicate rows were removed, where the same record appeared twice. Every other problem was fixed in place, so no real record was lost.
- A value was changed only when the right value could be proven, from the same row, another table, or a clear pattern.
- A missing value that could not be recovered stayed empty instead of being guessed.
- Unusual values were reviewed one by one, and real ones were kept.

## Row counts before and after cleaning

| Table | Raw rows | Clean rows | Difference |
|---|---|---|---|
| carriers | 5 | 5 | none |
| customer_orders | 151,500 | 150,000 | 1,500 duplicate order lines removed |
| products | 304 | 300 | 4 duplicate products removed |
| supplier_deliveries | 24,027 | 23,789 | 238 duplicate PO lines removed |
| suppliers | 43 | 40 | 3 duplicate suppliers removed |
| stock_levels | 1,753,200 | 1,754,400 | 1,200 missing rows rebuilt |
| stock_movements | 179,307 | 179,307 | none |
| warehouses | 8 | 8 | none |

## Problems and fixes by table

### carriers

| Column | Problem found | Fix in Silver | Why it matters |
|---|---|---|---|
| transport_mode | One carrier had its mode in lowercase (road) | Each mode written one way: Road, Air or Rail | Reports would show road and Road as two modes |
| sla_on_time_target | Two targets written as percentages (95%, 90%) instead of decimals | Removed the % sign and divided by 100 | These values could not be read as numbers, so the carrier target comparison would break |

### customer_orders

| Column | Problem found | Fix in Silver | Why it matters |
|---|---|---|---|
| whole row | 1,500 order lines appeared twice as exact copies | Kept one copy of each order_id + order_line_no | The copies would double sales, quantities and freight for those lines |
| customer_id | 457 lines have no customer code. It is missing on every line of those orders, so it cannot be recovered | Kept empty in Silver and shown as UNKNOWN in Gold | Guessing a customer would invent data. UNKNOWN keeps these lines in every total |
| carrier_id | 4,583 lines held the carrier name instead of its code | Replaced each name with its code, for example Swiftline Logistics with CR01 | These lines would not link to their carrier, so carrier results would miss them |
| customer_city | Spaces at the ends, mixed capitals, and 11 old or short city names, such as Bangalore and BLR for Bengaluru, or Gurgaon for Gurugram | Removed the spaces, wrote every city in capitals, and changed old names to current ones | The same city would appear under several names and split its orders |
| customer_state | Spaces at the ends and mixed capitals | Removed the spaces and wrote every state in capitals | The same state would appear more than once |
| region | Mixed capitals | Wrote every region in capitals | The same region would appear more than once |
| order_status | Short forms and spelling variants (DLVD, PART DELIVERED, PARTIAL, CANCELED, CNCL, IN-TRANSIT), plus spaces and mixed capitals | One spelling per status: DELIVERED, PARTIALLY DELIVERED, CANCELLED, IN TRANSIT | Every delivery result depends on the status |
| ordered_qty | 140 delivered lines had an extra zero typed, so the ordered quantity was 10 times the delivered quantity | Set ordered_qty to the delivered quantity on those lines | The status and the matching stock movement both prove the real quantity. Left alone, these lines would show large false shortfalls and lost sales |
| unit_price | Some prices carried an Rs. prefix, in two forms (Rs.25.00 and Rs. 25) | Removed the prefix, then converted to a number | Prices stored as text cannot be added or multiplied |
| discount | 30,128 values written as percentages (5%) instead of decimals (0.05) | Removed the % sign and divided by 100 | Mixed scales would make some discounts 100 times too large |
| order_date, promised_date, ship_date, delivered_date | Three date styles in each column: yyyy-mm-dd, dd/mm/yyyy and dd-Mon-yyyy | Read the slash dates as day first and converted every value to one date type | A slash date read the wrong way swaps the day and the month. A check showed the middle part never goes above 12, which proves the day comes first |

### products

| Column | Problem found | Fix in Silver | Why it matters |
|---|---|---|---|
| whole row | 4 products appeared twice, giving 304 rows for 300 products | Kept one copy of each product_id | A duplicate product would repeat every order line linked to it |
| product_name | 22 names had spaces at the ends or double spaces inside | Removed the extra spaces | The same product could appear under two names |
| category, sub_category | Spaces and mixed capitals: 12 spellings for 5 categories, and 43 spellings for 31 sub-categories | Removed the spaces and wrote every value in capitals | The same category would appear under several spellings |
| unit_cost | 6 products had no cost | Filled from the cost on that product's purchase orders | Each product has one cost across all its purchase orders (checked), so the right cost is known. Without it, stock value would be wrong |
| unit_price | 16 prices carried an Rs. prefix | Removed the prefix, then converted to a number | Prices stored as text cannot be used in calculations |

### supplier_deliveries

| Column | Problem found | Fix in Silver | Why it matters |
|---|---|---|---|
| whole row | 238 PO lines appeared twice | Kept one copy of each po_id + po_line_no | The copies would double ordered and received quantities |
| supplier_id | Supplier codes not all in the standard SUP + 3 digits format, including 346 lines written in lowercase | Brought every code to SUP followed by 3 digits, in capitals | These lines would not link to their supplier |
| po_status | Short forms and variants (RCVD, PART RCVD, PARTIAL, CANCELED), plus mixed capitals | One spelling per status: RECEIVED, PARTIALLY RECEIVED, OPEN, CANCELLED | Every supplier result depends on the status |
| rejected_qty | 6,364 received lines had no rejected quantity | Set it to 0 on lines that were received | An empty value here means nothing was rejected. Left empty, received minus rejected would come out empty |
| po_date, promised_date, received_date | Slash dates (dd/mm/yyyy) mixed with yyyy-mm-dd | Read the slash dates as day first and converted every value to one date type | Same reason as in customer_orders |

### suppliers

| Column | Problem found | Fix in Silver | Why it matters |
|---|---|---|---|
| whole row | 3 suppliers appeared twice (SUP007, SUP018, SUP033). The second copies had extra spaces, capital emails and a leading 0 on the phone | Kept one copy of each supplier. Once cleaned, the copies were identical | A duplicate supplier would repeat every purchase order linked to it |
| supplier_name | Spaces at the ends and double spaces | Removed the extra spaces | The same supplier could appear under two names |
| contact_email | 9 emails written in capitals | Wrote every email in lowercase | One style keeps the emails consistent and easy to match |
| city | The old name Mysore | Changed to MYSURU and wrote every city in capitals | Matches the current city name used in the other tables |
| phone | Only 22 of 43 phones were clean 10-digit numbers. The rest had a leading 0 (7), a hyphen (4), or +91 with spaces (10) | Removed spaces, plus signs and hyphens, then kept the last 10 digits | One format makes every number usable |

### stock_levels

| Column | Problem found | Fix in Silver | Why it matters |
|---|---|---|---|
| product_id | 8,697 values with spaces, and four formats: P0001, p0001, P1 and p1 | Removed the spaces, wrote the codes in capitals and padded them to P followed by 4 digits | These rows would not link to their product |
| on_hand_qty | 166 negative stock counts. They are sign typos: once the minus sign is removed, every one of them agrees with that day's stock movements in the stock balance check | Removed the minus sign | Stock on hand can never be negative |
| missing days | 4 warehouse-days had no stock rows at all, 1,200 rows in total: WH08 on 2025-01-15, WH07 on 2025-05-17, WH04 on 2025-05-26 and WH06 on 2025-12-25 | Rebuilt each missing row as the previous day's stock plus that day's movements | Every product needs a stock figure for every day. The stock balance check proves the rebuilt rows are right |

### stock_movements

| Column | Problem found | Fix in Silver | Why it matters |
|---|---|---|---|
| movement_type | Short forms and mixed capitals (Adj, ADJ, Dispatch, DSP, RCPT, Receipt) | One spelling per type: RECEIPT, DISPATCH, ADJUSTMENT | The same type would appear under several names |
| movement_timestamp | 38,107 timestamps written as dd/mm/yyyy hh:mi:ss, mixed with yyyy-mm-dd hh:mi:ss | Read the slash dates as day first and converted every value to one date and time type | A slash date read the wrong way would place the movement on the wrong day and break the stock balance |

### warehouses

| Column | Problem found | Fix in Silver | Why it matters |
|---|---|---|---|
| warehouse_name | One name with a leading space (Pune Hub) and two in the wrong case (HYDERABAD HUB, Mumbai hub) | Removed the space and wrote every name in the same style | Names appear in every warehouse report |
| city | The old name Gurgaon | Changed to GURUGRAM and wrote every city in capitals | Matches the current city name used in the other tables |
| region | Two spellings of one region (south and South) | Wrote every region in capitals | The same region would appear twice |
| capacity_units | 3 values carried the word Units after the number | Removed the word, then converted to a number | Capacity stored as text cannot be compared with stock |

## Checked and kept as they are

- **High prices on some order lines:** every price above the outlier limit is the real list price of an expensive product, for example the Pressure Cooker Pro 5 L at Rs. 4,710.
- **High freight costs:** measured per delivered unit, each carrier stays within its usual range. Air freight is simply the most expensive.
- **Blank customer codes:** kept empty, as explained above, and shown as UNKNOWN in Gold.

## Proof after cleaning

- Every Silver table matches its expected clean row count.
- All 52 Silver checks pass: 30 on single tables and 22 between tables. These include the stock balance, where yesterday's stock plus today's movements equals today's stock, for every product, warehouse and day.
- All 13 Gold checks pass: one row per code in every dimension, no fact row without its dimensions, and every fact matching its Silver row count.
