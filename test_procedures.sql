/* test_procedures.sql: checks that the procedures and trigger work.

   Run it on a fresh load, because the expected numbers come from the sample
   data and the checks add orders, interactions and a product:
       mysql -u root -p < schema.sql
       mysql --local-infile=1 -u root -p < load_data.sql
       mysql -u root -p < "Stored procedures.sql"
       mysql -u root -p < P1.sql
       mysql -u root -p < Triggers.sql
       mysql -t -u root -p < test_procedures.sql
   Every row of the last table should say PASS. */

USE ecommerce;

DROP TEMPORARY TABLE IF EXISTS test_results;
CREATE TEMPORARY TABLE test_results (
    n         INT AUTO_INCREMENT PRIMARY KEY,
    check_name VARCHAR(120),
    expected  VARCHAR(120),
    got       VARCHAR(120),
    result    VARCHAR(4)
);

-- Helper: calls PlaceOrder and returns the error message (or 'no error').
DROP PROCEDURE IF EXISTS test_place_order;
DELIMITER //
CREATE PROCEDURE test_place_order(IN p_user INT, IN p_product INT, IN p_qty INT,
                                  OUT p_message VARCHAR(255))
BEGIN
    DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
        GET DIAGNOSTICS CONDITION 1 p_message = MESSAGE_TEXT;
    SET p_message = 'no error';
    CALL PlaceOrder(p_user, p_product, p_qty);
END //
DELIMITER ;

-- 1. An order that would leave product 11 (107 in stock) under 50 is refused.
CALL test_place_order(10, 11, 60, @msg);
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'PlaceOrder(10, 11, 60) is refused',
       'Stock Warning: Stock size is less than 50.', @msg,
       IF(@msg = 'Stock Warning: Stock size is less than 50.', 'PASS', 'FAIL');
INSERT INTO test_results (check_name, expected, got, result)
SELECT '... and changes nothing', 'stock 107, 100 orders',
       CONCAT('stock ', (SELECT Inventory FROM products WHERE Product_ID = 11),
              ', ', (SELECT COUNT(*) FROM orders), ' orders'),
       IF((SELECT Inventory FROM products WHERE Product_ID = 11) = 107
          AND (SELECT COUNT(*) FROM orders) = 100, 'PASS', 'FAIL');

-- 2. A normal order goes through, gets its own price and reduces stock.
CALL test_place_order(10, 10, 1, @msg);
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'PlaceOrder(10, 10, 1) succeeds', 'no error', @msg,
       IF(@msg = 'no error', 'PASS', 'FAIL');
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'Product 10 stock goes from 890 to 889', '889',
       (SELECT Inventory FROM products WHERE Product_ID = 10),
       IF((SELECT Inventory FROM products WHERE Product_ID = 10) = 889, 'PASS', 'FAIL');
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'New order 101 has price 1 x 98.00', '101, customer 10, 98.00',
       (SELECT CONCAT(Order_ID, ', customer ', User_ID, ', ', Price)
          FROM orders ORDER BY Order_ID DESC LIMIT 1),
       IF((SELECT CONCAT(Order_ID, ', customer ', User_ID, ', ', Price)
             FROM orders ORDER BY Order_ID DESC LIMIT 1) = '101, customer 10, 98.00',
          'PASS', 'FAIL');
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'Other orders keep their (empty) price', '100 with no price',
       CONCAT((SELECT COUNT(*) FROM orders WHERE Price IS NULL), ' with no price'),
       IF((SELECT COUNT(*) FROM orders WHERE Price IS NULL) = 100, 'PASS', 'FAIL');

-- 3. Bad input is refused and rolled back.
CALL test_place_order(10, 10, 0, @msg);
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'PlaceOrder with quantity 0 is refused', 'Quantity must be at least 1.', @msg,
       IF(@msg = 'Quantity must be at least 1.', 'PASS', 'FAIL');
CALL test_place_order(10, 999, 1, @msg);
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'PlaceOrder for product 999 is refused', 'Unknown product.', @msg,
       IF(@msg = 'Unknown product.', 'PASS', 'FAIL');
CALL test_place_order(999, 10, 1, @msg);
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'PlaceOrder for customer 999 is rolled back', 'stock 889, 101 orders',
       CONCAT('stock ', (SELECT Inventory FROM products WHERE Product_ID = 10),
              ', ', (SELECT COUNT(*) FROM orders), ' orders'),
       IF((SELECT Inventory FROM products WHERE Product_ID = 10) = 889
          AND (SELECT COUNT(*) FROM orders) = 101, 'PASS', 'FAIL');

-- 4. The trigger rescores a pair when a new interaction comes in.
--    Customer 26 and product 16 have View (0.1) and Read Specification (0.3),
--    score 0.20. Adding Brought (1.0) gives (0.1 + 0.3 + 1.0) / 3 = 0.47.
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'Score for customer 26, product 16 before', '0.20',
       (SELECT Recommendation_Score FROM recommendation WHERE User_ID = 26 AND Product_ID = 16),
       IF((SELECT Recommendation_Score FROM recommendation
            WHERE User_ID = 26 AND Product_ID = 16) = 0.20, 'PASS', 'FAIL');
INSERT INTO interaction (Interaction_ID, User_ID, Product_ID, Interaction_Type_ID, i_date)
VALUES (999001, 26, 16, 3, '2023-09-04 10:00:00');
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'Score after a Brought interaction', '0.47, latest interaction 999001',
       (SELECT CONCAT(Recommendation_Score, ', latest interaction ', Interaction_ID)
          FROM recommendation WHERE User_ID = 26 AND Product_ID = 16),
       IF((SELECT CONCAT(Recommendation_Score, ', latest interaction ', Interaction_ID)
             FROM recommendation WHERE User_ID = 26 AND Product_ID = 16)
          = '0.47, latest interaction 999001', 'PASS', 'FAIL');

-- 5. A score that doesn't change still leaves one row (the old ROW_COUNT()
--    version inserted a duplicate here).
SELECT User_ID, Product_ID INTO @u, @p
  FROM recommendation WHERE Recommendation_Score = 1.00
 ORDER BY User_ID, Product_ID LIMIT 1;
INSERT INTO interaction (Interaction_ID, User_ID, Product_ID, Interaction_Type_ID, i_date)
VALUES (999002, @u, @p, 3, '2023-09-04 10:05:00');
INSERT INTO test_results (check_name, expected, got, result)
SELECT CONCAT('Same score again (customer ', @u, ', product ', @p, ')'),
       '1 row, score 1.00',
       CONCAT((SELECT COUNT(*) FROM recommendation WHERE User_ID = @u AND Product_ID = @p),
              ' row, score ',
              (SELECT MAX(Recommendation_Score) FROM recommendation
                WHERE User_ID = @u AND Product_ID = @p)),
       IF((SELECT COUNT(*) FROM recommendation WHERE User_ID = @u AND Product_ID = @p) = 1
          AND (SELECT MAX(Recommendation_Score) FROM recommendation
                WHERE User_ID = @u AND Product_ID = @p) = 1.00, 'PASS', 'FAIL');

-- 6. A first interaction for a new pair adds a row.
INSERT INTO interaction (Interaction_ID, User_ID, Product_ID, Interaction_Type_ID, i_date)
VALUES (999003, 100, 25, 4, '2023-09-04 10:10:00');
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'New pair (customer 100, product 25) gets a row', '427 + 1 = 428 rows, score 0.50',
       CONCAT((SELECT COUNT(*) FROM recommendation), ' rows, score ',
              (SELECT Recommendation_Score FROM recommendation
                WHERE User_ID = 100 AND Product_ID = 25)),
       IF((SELECT COUNT(*) FROM recommendation) = 428
          AND (SELECT Recommendation_Score FROM recommendation
                WHERE User_ID = 100 AND Product_ID = 25) = 0.50, 'PASS', 'FAIL');

-- 7. AddProduct restocks a known product and creates a new one.
CALL AddProduct(11, '2TB Portable SSD', 1, 1, 25.00, 100);
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'AddProduct restocks product 11 by 100', '207, 25 products',
       CONCAT((SELECT Inventory FROM products WHERE Product_ID = 11), ', ',
              (SELECT COUNT(*) FROM products), ' products'),
       IF((SELECT Inventory FROM products WHERE Product_ID = 11) = 207
          AND (SELECT COUNT(*) FROM products) = 25, 'PASS', 'FAIL');
CALL AddProduct(26, 'Test Desk Lamp', 1, 1, 30.00, 300);
INSERT INTO test_results (check_name, expected, got, result)
SELECT 'AddProduct creates product 26', 'Test Desk Lamp, 300 in stock',
       (SELECT CONCAT(ProductName, ', ', Inventory, ' in stock')
          FROM products WHERE Product_ID = 26),
       IF((SELECT CONCAT(ProductName, ', ', Inventory, ' in stock')
             FROM products WHERE Product_ID = 26) = 'Test Desk Lamp, 300 in stock',
          'PASS', 'FAIL');

DROP PROCEDURE IF EXISTS test_place_order;

SELECT n, check_name, expected, got, result FROM test_results ORDER BY n;
SELECT CONCAT(SUM(result = 'PASS'), ' of ', COUNT(*), ' checks pass') AS summary
  FROM test_results;
