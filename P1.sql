/* P1.sql: the PlaceOrder procedure. Run after "Stored procedures.sql"
   (PlaceOrder calls ProcessOrders at the end).

   Fixed Dec 16, 2026. The first version read StockSize and inserted UserID
   and ProductID (the tables have Inventory, User_ID and Product_ID), its
   price UPDATE had no WHERE so it rewrote the price of every order, and
   nothing stopped two orders at the same moment from both passing the
   stock check. */

USE ecommerce;

DROP PROCEDURE IF EXISTS PlaceOrder;

DELIMITER //

CREATE PROCEDURE PlaceOrder(
    IN p_UserID     INT,
    IN p_ProductID  INT,
    IN p_Quantity   INT
)
BEGIN
    DECLARE currentStock INT;
    DECLARE unitPrice DECIMAL(10,2);
    DECLARE newOrderID INT;

    -- On any error, undo what this order did and pass the error to the caller.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_Quantity IS NULL OR p_Quantity <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Quantity must be at least 1.';
    END IF;

    START TRANSACTION;

    -- FOR UPDATE locks this product's row until COMMIT, so a second order
    -- for the same product waits here instead of reading the old stock.
    SELECT Inventory, Price INTO currentStock, unitPrice
      FROM products
     WHERE Product_ID = p_ProductID
       FOR UPDATE;

    IF currentStock IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Unknown product.';
    END IF;

    -- Refuse the order if it would leave fewer than 50 units in stock.
    IF currentStock - p_Quantity < 50 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Stock Warning: Stock size is less than 50.';
    END IF;

    -- Price is the line total for this order only.
    INSERT INTO orders (User_ID, Product_ID, Quantity, Order_Date, Price)
    VALUES (p_UserID, p_ProductID, p_Quantity, CURRENT_DATE(), p_Quantity * unitPrice);
    SET newOrderID = LAST_INSERT_ID();

    UPDATE products
       SET Inventory = Inventory - p_Quantity
     WHERE Product_ID = p_ProductID;

    COMMIT;

    CALL ProcessOrders(newOrderID);
END //

DELIMITER ;
