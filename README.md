# E-Commerce Data Management System

A relational database for an online store that records customers, products, orders and browsing behaviour, and uses that behaviour to score product recommendations. Built as a team database-design project (Group 14) in MySQL.

## What it covers

- **Schema design.** Eight related tables: customers, products, categories, brands, orders, interactions, interaction types and recommendations.
- **Recommendations from behaviour.** Each interaction type (for example a view or a purchase) carries a weight. A trigger turns every new interaction into a recommendation score for that customer and product.
- **Order and inventory logic.** Stored procedures place orders and add products. Triggers reduce stock when an order is placed and warn when stock runs low.
- **Business analytics.** SQL queries answer questions such as:
  - Who are the top customers by spending and by activity?
  - Which products sell best, overall and within each category?
  - At what hour are customers most active?
  - Which products are low on stock?
  - Which brands bring in the most revenue?
  - How does revenue split by gender and category?

## Data

Sample data, all fictional:

| Table | Rows |
| --- | --- |
| Customer | 100 |
| Products | 25 (the CSV also has 2 empty rows) |
| Category | 6 |
| Brands | 10 |
| Orders | 100 |
| Interaction | 530 |
| Interaction_Type | 5 |
| Recommendation | 530 |

## Files

| File | Contents |
| --- | --- |
| `*.csv` | Sample data for each table |
| `insert-scripts-all-tables.sql` | `orders` table definition and its sample rows |
| `P1.sql` | Order procedure with the low-stock check |
| `P2.sql` | `orders` table and inserts (phase 2 version) |
| `P3.sql` | Earlier analysis queries (phase 3 version, superseded) |
| `Functions.sql`, `Stored procedures.sql`, `Triggers.sql` | Order placement, product management and recommendation logic |
| `SQL Queries_Final.sql` | Analysis queries (the version to run) |
| `Sql Queries.sql` | Earlier analysis queries (superseded) |
| `check_queries.py` | Runs `SQL Queries_Final.sql` on the CSVs in SQLite, no MySQL needed |
| `Project_Report_Final.pdf` | Full project report |
| `Final_PPT.pptx` | Presentation slides |

## Run it

1. Create a database in MySQL 8: `CREATE DATABASE ecommerce; USE ecommerce;`
2. Import each CSV file as a table with the same name, for example with MySQL Workbench's Table Data Import Wizard. (`insert-scripts-all-tables.sql` can create and fill `orders` instead.)
3. Run the queries in `SQL Queries_Final.sql`.

The procedures and triggers (`P1.sql`, `Stored procedures.sql`, `Triggers.sql`) show the design but **do not run as written yet**. They use column and table names that differ from the CSV tables (for example `ProductID`, `StockSize` and `recommendationtable` instead of `Product_ID`, `Inventory` and `Recommendation`), and some are missing `DELIMITER` lines. `Functions.sql` is pseudo-code (for example `INPUT()`).

To check the analysis queries without MySQL:

```sh
python3 check_queries.py
```

It loads the CSVs into an in-memory SQLite database and prints every query's result. Only `EXTRACT(HOUR FROM ...)` is translated, because SQLite does not have it.

## Results on the sample data

Orders.csv leaves `Price` empty (in the design, the `PlaceOrder` procedure fills it), so every revenue figure is quantity × the product's unit price.

| Question | Answer |
| --- | --- |
| Top spender | Customer 32, Addison Hill, $1,218 |
| Most active customer | Customer 5, Jackson Wilson, 20 interactions |
| Customers with no order | 58 of 100 |
| Best-selling product | Smart Home Speaker, 29 units |
| Busiest hour | 8 AM, 284 interactions |
| Products under 200 in stock | 5, all Electronics |
| Top 3 brands by revenue | Visionary $3,382, SolarisTech $2,674, AegisGlow $2,565 |
| Biggest gender × category revenue | Female, Electronics, $5,626 |

## Tools

MySQL, SQL (DDL, DML, functions, stored procedures, triggers), relational modelling.

## License

GPL-3.0. See [LICENSE](LICENSE).
