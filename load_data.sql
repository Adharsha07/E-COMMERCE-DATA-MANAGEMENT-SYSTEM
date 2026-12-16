/* load_data.sql: loads the CSV files into the tables made by schema.sql.

   Run it from the repo folder, so the file names below are found, with the
   client's local-infile option on:
       mysql --local-infile=1 -u root -p < load_data.sql
   The server must allow it too. If MySQL says "Loading local data is
   disabled", run SET GLOBAL local_infile = 1; once as an admin.

   The CSV files end each line with \r\n (Windows line endings), which is
   why every LOAD DATA below says LINES TERMINATED BY '\r\n'.

   Load the data before creating the triggers, so loading the sample
   interactions doesn't run the scoring trigger 530 times. */

USE ecommerce;

LOAD DATA LOCAL INFILE 'Category.csv' INTO TABLE category
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    LINES TERMINATED BY '\r\n' IGNORE 1 LINES
    (Category_ID, CategoryName);

LOAD DATA LOCAL INFILE 'Brands.csv' INTO TABLE brands
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    LINES TERMINATED BY '\r\n' IGNORE 1 LINES
    (BrandName, Brand_ID);

LOAD DATA LOCAL INFILE 'Customer.csv' INTO TABLE customer
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    LINES TERMINATED BY '\r\n' IGNORE 1 LINES
    (CustomerID, Name, Email, Age, Gender, Address);

-- Products.csv ends with two empty rows (",,,,,"), so it goes through a
-- staging table and only rows with a Product_ID are kept.
CREATE TEMPORARY TABLE products_staging (
    Product_ID VARCHAR(20), ProductName VARCHAR(255), Category_ID VARCHAR(20),
    Brand_ID VARCHAR(20), Price VARCHAR(20), Inventory VARCHAR(20)
);
LOAD DATA LOCAL INFILE 'Products.csv' INTO TABLE products_staging
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    LINES TERMINATED BY '\r\n' IGNORE 1 LINES;
INSERT INTO products (Product_ID, ProductName, Category_ID, Brand_ID, Price, Inventory)
    SELECT Product_ID, ProductName, Category_ID, Brand_ID, Price, Inventory
    FROM products_staging
    WHERE TRIM(Product_ID) <> '';
DROP TEMPORARY TABLE products_staging;

-- Order_Date is written as month/day/year in the CSV, and Price is empty.
LOAD DATA LOCAL INFILE 'Orders.csv' INTO TABLE orders
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    LINES TERMINATED BY '\r\n' IGNORE 1 LINES
    (Order_ID, User_ID, Product_ID, Quantity, @order_date, @price)
    SET Order_Date = STR_TO_DATE(@order_date, '%c/%e/%Y'),
        Price = NULLIF(TRIM(@price), '');

LOAD DATA LOCAL INFILE 'Interaction_Type.csv' INTO TABLE interaction_type
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    LINES TERMINATED BY '\r\n' IGNORE 1 LINES
    (InteractionName, Interaction_ID, Weightage);

LOAD DATA LOCAL INFILE 'Interaction.csv' INTO TABLE interaction
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    LINES TERMINATED BY '\r\n' IGNORE 1 LINES
    (Interaction_ID, User_ID, Product_ID, Interaction_Type_ID, i_date);

-- Recommendation.csv has one row per interaction and an empty score, so it
-- isn't loaded as is. Instead each customer and product pair gets one row:
-- the average weight of its interactions (the same rule as
-- CalculateRecommendationScore) and the id of its latest interaction.
INSERT INTO recommendation (Interaction_ID, User_ID, Product_ID, Recommendation_Score)
SELECT
    (SELECT i2.Interaction_ID
       FROM interaction i2
      WHERE i2.User_ID = i.User_ID AND i2.Product_ID = i.Product_ID
      ORDER BY i2.i_date DESC, i2.Interaction_ID DESC
      LIMIT 1),
    i.User_ID,
    i.Product_ID,
    AVG(it.Weightage)
FROM interaction i
JOIN interaction_type it ON i.Interaction_Type_ID = it.Interaction_ID
GROUP BY i.User_ID, i.Product_ID;

SELECT 'customer' AS table_name, COUNT(*) AS row_count FROM customer
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'category', COUNT(*) FROM category
UNION ALL SELECT 'brands', COUNT(*) FROM brands
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'interaction', COUNT(*) FROM interaction
UNION ALL SELECT 'interaction_type', COUNT(*) FROM interaction_type
UNION ALL SELECT 'recommendation', COUNT(*) FROM recommendation;
