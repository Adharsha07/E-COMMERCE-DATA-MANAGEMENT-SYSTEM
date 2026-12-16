/* Stored procedures.sql: ProcessOrders, AddProduct and
   CalculateRecommendationScore. Run after schema.sql and load_data.sql.

   Fixed Dec 16, 2026. The first version used names that aren't in the tables
   (ProductID, StockSize, recommendationtable, RecommendationScore,
   TimeStamp), had no DELIMITER lines, and lost the line breaks in AddProduct
   so its INSERT and UPDATE were inside comments. */

USE ecommerce;

DROP PROCEDURE IF EXISTS ProcessOrders;
DROP PROCEDURE IF EXISTS AddProduct;
DROP PROCEDURE IF EXISTS CalculateRecommendationScore;

DELIMITER //

/* Confirmation message for a placed order. PlaceOrder calls it at the end.
   (A trigger can't call it: MySQL doesn't let a trigger return rows.) */
CREATE PROCEDURE ProcessOrders(IN newOrderID INT)
BEGIN
    SELECT CONCAT('Order placed successfully! Order ID: ', newOrderID) AS message;
END //

/* Adds stock to a product, or creates the product if its id is new.
   Products need a brand, so the brand id is a parameter. The category is
   passed by id only; its name already lives in the category table. */
CREATE PROCEDURE AddProduct(
    IN p_ProductID    INT,
    IN p_ProductName  VARCHAR(255),
    IN p_CategoryID   INT,
    IN p_BrandID      INT,
    IN p_Price        DECIMAL(10,2),
    IN p_Quantity     INT
)
BEGIN
    IF p_Quantity IS NULL OR p_Quantity < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Quantity to add must be 0 or more.';
    END IF;

    IF EXISTS (SELECT 1 FROM products WHERE Product_ID = p_ProductID) THEN
        -- Known product: only the stock changes.
        UPDATE products
           SET Inventory = Inventory + p_Quantity
         WHERE Product_ID = p_ProductID;
    ELSE
        INSERT INTO products (Product_ID, ProductName, Category_ID, Brand_ID, Price, Inventory)
        VALUES (p_ProductID, p_ProductName, p_CategoryID, p_BrandID, p_Price, p_Quantity);
    END IF;
END //

/* Recommendation score for one customer and product: the average weight of
   every interaction between them (View 0.1 ... Brought 1.0). Writes one row
   per pair, with the id of the latest interaction.

   The first version updated the row and inserted a new one if ROW_COUNT()
   was 0. In MySQL, ROW_COUNT() after an UPDATE counts rows that changed, so
   when the score stayed the same it returned 0 and a duplicate row went in.
   The primary key on (User_ID, Product_ID) plus ON DUPLICATE KEY UPDATE does
   the insert-or-update in one statement. */
CREATE PROCEDURE CalculateRecommendationScore(IN p_UserID INT, IN p_ProductID INT)
BEGIN
    DECLARE mean_score DECIMAL(5,2);
    DECLARE interaction_id_value INT;

    SELECT AVG(it.Weightage) INTO mean_score
      FROM interaction i
      JOIN interaction_type it ON i.Interaction_Type_ID = it.Interaction_ID
     WHERE i.User_ID = p_UserID AND i.Product_ID = p_ProductID;

    IF mean_score IS NOT NULL THEN
        SELECT Interaction_ID INTO interaction_id_value
          FROM interaction
         WHERE User_ID = p_UserID AND Product_ID = p_ProductID
         ORDER BY i_date DESC, Interaction_ID DESC
         LIMIT 1;

        INSERT INTO recommendation (Interaction_ID, User_ID, Product_ID, Recommendation_Score)
        VALUES (interaction_id_value, p_UserID, p_ProductID, mean_score)
        ON DUPLICATE KEY UPDATE
            Recommendation_Score = mean_score,
            Interaction_ID = interaction_id_value;
    END IF;
END //

DELIMITER ;
