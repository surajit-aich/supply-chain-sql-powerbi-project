# Business Brief: Supply Chain Analytics

*A fictional Indian wholesale distributor | January 2024 to December 2025 | Simulated data*

## 1. Who the Company Is

A wholesale distributor of everyday consumer goods in India. It does not make anything. It buys goods from suppliers in bulk and sells them to shops and businesses across the country.

| Point | Detail |
|---|---|
| Business type | Wholesale trading (distribution) |
| Products | 300 products in 5 categories: grocery, personal care, home and kitchen, electronics accessories, stationery |
| Suppliers | 40 companies it buys from |
| Warehouses | 8 hubs across India |
| Customers | About 2,000 shops and businesses in 63 cities (kirana stores, supermarkets, offices) |
| Transport | 5 hired transporters (road, rail and air) |
| Period | 2 years: January 2024 to December 2025 |

## 2. How the Business Works

**Flow: Supplier → Warehouse → Customer**

1. **Buy:** the company raises purchase orders with suppliers, and the goods arrive at the warehouses.
2. **Store:** the goods wait in the 8 warehouses. When stock falls to the reorder point, the company buys again.
3. **Sell:** customers place orders, a warehouse packs them, and a transporter delivers them. Delivery is promised in 2 to 7 days.

Each warehouse is a distribution centre. It stores goods in bulk and also sends orders directly to customers, so there is no smaller store in between. One hub serves many cities. The Delhi NCR Hub, for example, serves 14 cities, from Delhi and Noida to Lucknow, Jammu and Gwalior.

## 3. The Problem

The company is growing, but management keeps hearing complaints and does not know where they come from.

- **Customers complain:** orders arrive late or incomplete, especially in the festive season and in some regions.
- **Warehouses are uneven:** some keep running out of products while others hold too much of the same products.
- **Money is stuck in stock:** a lot of cash is tied up in inventory, but products still run out.
- **Some suppliers seem unreliable:** they deliver late or short, and nobody has measured how much this hurts.
- **Transport is a big cost:** the company pays 5 transporters, but no one knows which ones are worth what they charge.

> **Core problem:** management sees the symptoms but not the causes. Is it stock, suppliers, transport or warehouses?

## 4. Who Is Asking

| Person | Their worry | Their question |
|---|---|---|
| Head of Supply Chain | Customer complaints | How often do we deliver on time and in full, and why do we fail? |
| Inventory Manager | Stockouts and overstock | Which products run out, where, and where are we holding too much? |
| Procurement Manager | Supplier reliability | Which suppliers are late or short, and does that cause our stockouts? |
| Logistics Manager | Transport delays and cost | Which transporters and routes are slow, and are they keeping their promise? |
| Finance Head (CFO) | Cash stuck in stock | How much money is blocked in stock, what does it cost, and how much do we lose from stockouts? |

## 5. What the Business Wants

**Requirement 1: One reliable source of data.** The data sits in messy exports from three systems: sales, purchasing and warehouse. The business wants it cleaned and combined into one data warehouse that everyone can trust.

**Requirement 2: A simple dashboard.** Managers want 3 pages they can check every month to see delivery, stock and supplier performance.

**Requirement 3: Answers and actions.** Not just charts, but clear findings: what is going wrong, where, why, how much it costs in rupees, and what to fix first.

## 6. Scope

| Part | Requirement | Status |
|---|---|---|
| Data warehouse in SQL Server (Bronze, Silver and Gold layers) | 1 | Completed |
| Dashboard in Power BI | 2 | Next phase |
| Analysis and recommendations | 3 | Next phase |

**Not included:**

- Demand forecasting and machine learning
- Customer payments and returns, because the source data does not have them

## 7. How Success Is Measured

| Person | Measure | What it means |
|---|---|---|
| Head of Supply Chain | OTIF % | Share of order lines delivered both on time and in full |
| Inventory Manager | Stockout rate | How often a product has zero stock at a warehouse |
| Inventory Manager | Days of inventory | Average number of days stock is held before it sells |
| Procurement Manager | Supplier on-time % | Share of purchase order lines received by the promised date |
| Procurement Manager | Supplier in-full % | Share of purchase order lines where the good units received match the order |
| Logistics Manager | On-time % against target | Each transporter's on-time deliveries compared with the target it promised |
| Logistics Manager | Freight cost % | Freight cost as a share of net sales |
| Finance Head (CFO) | Stock value | Money held in stock, at purchase cost |
| Finance Head (CFO) | Holding cost | What it costs to keep that stock |
| Finance Head (CFO) | Lost sales | Value of ordered units that were never delivered |

## 8. What Success Looks Like

At the end of the project, management should be able to say:

> "Now we know our delivery failures come mostly from X, our stockouts are caused by Y at these hubs, these suppliers cost us ₹Z in lost sales, and here are the 3 things we will fix first."

X, Y and Z are the answers this project has to find.
