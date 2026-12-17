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

## Architecture and flow

### Architecture diagram
This shows how the sample CSV files, the setup scripts, the eight MySQL tables, the stored procedures, the trigger and the analysis queries fit together.

```mermaid
flowchart TB
    subgraph Inputs["Inputs"]
        direction LR
        CSV["8 sample CSV files<br/>Customer.csv, Orders.csv and others"]
        SCHEMA["schema.sql<br/>creates database ecommerce"]
    end

    subgraph Setup["Loading and stored procedures"]
        LOAD["load_data.sql<br/>LOAD DATA LOCAL INFILE"]
        PO["PlaceOrder<br/>P1.sql"]
        ADD["AddProduct<br/>Stored procedures.sql"]
        PROC["ProcessOrders<br/>confirmation message"]
    end

    subgraph DB["MySQL 8 database ecommerce"]
        CA[("category")]
        BR[("brands")]
        CU[("customer")]
        IT[("interaction_type<br/>Weightage")]
        PR[("products<br/>Price, Inventory")]
        OR[("orders")]
        IN[("interaction")]
        TRG["Trigger AfterInsertRecommendation<br/>Triggers.sql"]
        CALC["CalculateRecommendationScore<br/>Stored procedures.sql"]
        RE[("recommendation<br/>one row per customer and product")]
    end

    subgraph Analysis["Analysis and checks"]
        Q["SQL Queries_Final.sql<br/>9 analysis queries"]
        CHK["check_queries.py<br/>same queries on SQLite in memory"]
        TESTS["test_procedures.sql<br/>15 PASS or FAIL checks"]
    end

    SCHEMA -- "creates the 8 tables" --> DB
    CSV -- "read by" --> LOAD
    LOAD -- "loads the CSVs into the tables" --> DB
    CA -- "Category_ID" --> PR
    BR -- "Brand_ID" --> PR
    CU -- "User_ID" --> OR
    PR -- "Product_ID" --> OR
    CU -- "User_ID" --> IN
    PR -- "Product_ID" --> IN
    IT -- "Interaction_Type_ID" --> IN
    PO -- "locks row, checks stock, reduces Inventory" --> PR
    PO -- "inserts order with its Price" --> OR
    PO -- "calls after COMMIT" --> PROC
    ADD -- "restock or new product" --> PR
    IN -- "AFTER INSERT" --> TRG
    TRG --> CALC
    CALC -- "ON DUPLICATE KEY UPDATE" --> RE
    DB -- "joins and GROUP BY" --> Q
    CSV -. "loaded into SQLite" .-> CHK
    CHK -. "runs" .-> Q
    DB -. "procedures and trigger checked by" .-> TESTS
```

`schema.sql` creates the eight tables with their keys, and `load_data.sql` fills them from the CSV files; it skips the two empty rows in `Products.csv` and builds the recommendation table from the interactions instead of loading `Recommendation.csv` as is. `PlaceOrder` and `AddProduct` are called by the user and change `products` and `orders`, while the trigger lives in the database: every new row in `interaction` fires `AfterInsertRecommendation`, which calls `CalculateRecommendationScore` to rewrite that customer and product's score. The analysis queries join the tables to answer the business questions, `check_queries.py` runs the same queries on the CSVs in SQLite, and `test_procedures.sql` checks the procedures and the trigger.

### Step-by-step flow
This follows a fresh setup, then what happens when an order is placed or a new interaction comes in.

```mermaid
flowchart TD
    S(["Start: run the scripts in the README order"])
    A["schema.sql drops and recreates<br/>database ecommerce"]
    B["load_data.sql loads the CSVs<br/>and builds recommendation scores"]
    C["Create procedures, PlaceOrder<br/>and the trigger, after the data load"]
    R{"What comes in next?"}
    P1{"Quantity at least 1?"}
    P2["START TRANSACTION<br/>lock the product row FOR UPDATE"]
    P3{"Product exists?"}
    P4{"Stock left after the order<br/>at least 50?"}
    P5["Insert the order with quantity times unit price<br/>reduce Inventory"]
    P6{"Insert accepted,<br/>for example customer exists?"}
    P7["COMMIT, then ProcessOrders<br/>prints the new Order ID"]
    X(["End: order refused, ROLLBACK,<br/>nothing saved"])
    I1["Trigger AfterInsertRecommendation fires"]
    I2["Average the Weightage of every interaction<br/>for that customer and product"]
    I3["Insert or update that pair's row<br/>in recommendation"]
    Q1["Run SQL Queries_Final.sql<br/>or python3 check_queries.py"]
    E(["End: updated tables and query results"])

    S --> A --> B --> C --> R
    R -- "CALL PlaceOrder" --> P1
    P1 -- "no" --> X
    P1 -- "yes" --> P2 --> P3
    P3 -- "no" --> X
    P3 -- "yes" --> P4
    P4 -- "no" --> X
    P4 -- "yes" --> P5 --> P6
    P6 -- "no" --> X
    P6 -- "yes" --> P7 --> E
    R -- "INSERT INTO interaction" --> I1 --> I2 --> I3 --> E
    R -- "analysis" --> Q1 --> E
```

`PlaceOrder` has four ways to refuse an order: a quantity below 1, an unknown product, stock that would drop under 50, or an insert the database rejects (such as an unknown customer). In every case the exit handler rolls back and passes the error to the caller, so nothing is half saved. The recommendation path has no refusal: the score is always recalculated from all of the pair's interactions, and one row per customer and product is kept.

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
