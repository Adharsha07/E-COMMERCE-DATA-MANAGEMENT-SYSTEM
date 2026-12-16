# E-Commerce Data Management System

A relational database for an online store that records customers, products, orders and browsing behaviour, and uses that behaviour to score product recommendations. Built as a team database-design project (Group 14) in MySQL.

## What it covers

- **Schema design.** Eight related tables: customers, products, categories, brands, orders, interactions, interaction types and recommendations.
- **Recommendations from behaviour.** Each interaction type (for example a view or a purchase) carries a weight. A trigger turns every new interaction into a recommendation score for that customer and product.
- **Order and inventory logic.** The `PlaceOrder` procedure refuses an order that would leave fewer than 50 units in stock, otherwise it saves the order with its price and reduces stock, all in one transaction. `AddProduct` restocks a product or adds a new one.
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
| Recommendation | 530 in the CSV, one per interaction with an empty score. `load_data.sql` builds 427 instead, one per customer and product |

## Files

| File | Contents |
| --- | --- |
| `*.csv` | Sample data for each table |
| `schema.sql` | Creates the `ecommerce` database and all eight tables, with primary and foreign keys |
| `load_data.sql` | Loads the CSVs into those tables and builds the recommendation scores |
| `Stored procedures.sql` | `ProcessOrders`, `AddProduct` and `CalculateRecommendationScore` |
| `P1.sql` | `PlaceOrder`, the order procedure with the low-stock check |
| `Triggers.sql` | `AfterInsertRecommendation`, which rescores a customer and product on every new interaction |
| `test_procedures.sql` | 15 checks of the procedures and the trigger |
| `insert-scripts-all-tables.sql` | `orders` table definition and 98 sample rows (an older, standalone version) |
| `P2.sql` | Same `orders` table and inserts (phase 2 version) |
| `P3.sql` | Earlier analysis queries (phase 3 version, superseded) |
| `Functions.sql` | Design sketch from the report: pseudo-code for an interactive order function, plus the first, broken versions of the procedures and triggers. Not runnable |
| `SQL Queries_Final.sql` | Analysis queries (the version to run) |
| `Sql Queries.sql` | Earlier analysis queries (superseded) |
| `check_queries.py` | Runs `SQL Queries_Final.sql` on the CSVs in SQLite, no MySQL needed |
| `Project_Report_Final.pdf` | Full project report |
| `Final_PPT.pptx` | Presentation slides |

## Run it

You need MySQL 8. Run these from the repo folder, so the scripts find the CSV files:

```sh
mysql -u root -p < schema.sql
mysql --local-infile=1 -u root -p < load_data.sql
mysql -u root -p < "Stored procedures.sql"
mysql -u root -p < P1.sql
mysql -u root -p < Triggers.sql
mysql -u root -p ecommerce < "SQL Queries_Final.sql"
mysql -t -u root -p < test_procedures.sql
```

`schema.sql` drops and recreates the `ecommerce` database, so running the list again gives a clean start. The tests add an order, interactions and a product, so the query results below are from before the tests. If `load_data.sql` says "Loading local data is disabled", run `SET GLOBAL local_infile = 1;` once as an admin. Load the data before `Triggers.sql`, or loading the 530 sample interactions runs the scoring trigger 530 times.

Try the procedures yourself on a fresh load (reload before running the tests, which expect one too):

```sql
USE ecommerce;
CALL PlaceOrder(10, 11, 60);   -- refused: it would leave product 11 with 47 units
CALL PlaceOrder(10, 10, 1);    -- order 101, price 98.00, product 10 stock 890 -> 889
INSERT INTO interaction VALUES (999001, 26, 16, 3, NOW());
SELECT * FROM recommendation WHERE User_ID = 26 AND Product_ID = 16;  -- 0.20 -> 0.47
```

### What the tests check

`test_procedures.sql` prints one row per check. On MySQL 8.0.46, all 15 pass:

- `PlaceOrder` refuses an order that would leave fewer than 50 in stock, and changes nothing when it does.
- A normal order saves its own price (quantity × unit price), reduces stock by its quantity, and leaves the other orders alone.
- A quantity of 0, an unknown product or an unknown customer is refused, and nothing is half-saved.
- A new interaction rescores that customer and product (0.20 to 0.47 for customer 26 and product 16), a score that stays the same keeps one row, and a new pair gets its first row.
- `AddProduct` restocks an existing product and creates a new one.

### What changed on Dec 16, 2026

The first versions of the procedures and triggers didn't run. They used names that aren't in the tables (`ProductID`, `StockSize`, `Stock`, `recommendationtable`, `RecommendationScore`, `TimeStamp`), had no `DELIMITER` lines, and lost line breaks in `AddProduct`. Beyond the names:

- `PlaceOrder` updated the price of **every** order (its `UPDATE` had no `WHERE`), and two orders at the same moment could both pass the stock check. It now locks the product row and runs as one transaction.
- `CalculateRecommendationScore` inserted a duplicate row whenever a score didn't change, because MySQL's `ROW_COUNT()` counts changed rows, not matched ones. It now uses a primary key on (customer, product) and `INSERT ... ON DUPLICATE KEY UPDATE`.
- Two triggers were removed. `trigger_placeorder` reduced stock a second time after `PlaceOrder` and returned rows, which MySQL doesn't allow in a trigger. `trigger_AddProduct` wrote to the table it fires on, which MySQL also forbids.
- `AddProduct` now takes a brand id, because every product needs a brand.

To check the analysis queries without MySQL:

```sh
python3 check_queries.py
```

It loads the CSVs into an in-memory SQLite database and prints every query's result. Only `EXTRACT(HOUR FROM ...)` is translated, because SQLite does not have it. MySQL 8.0.46 gives the same results.

## Results on the sample data

Orders.csv leaves `Price` empty (`PlaceOrder` fills it for new orders), so every revenue figure is quantity × the product's unit price.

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
