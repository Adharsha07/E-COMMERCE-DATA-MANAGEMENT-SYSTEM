/* Triggers.sql: run after "Stored procedures.sql" and P1.sql, and after
   load_data.sql (otherwise loading the 530 sample interactions fires the
   trigger 530 times).

   Fixed Dec 16, 2026. The first version had three triggers. One is kept:

   - AfterInsertRecommendation (kept): every new interaction recalculates
     that customer's score for that product.

   Two are removed, because they can't work in MySQL:

   - trigger_placeorder (on Orders) reduced stock a second time after
     PlaceOrder already had, used a column called Stock, and called
     ProcessOrders, which returns rows; MySQL doesn't let a trigger return
     rows. PlaceOrder now reduces stock and prints the confirmation itself.
   - trigger_AddProduct (on Products) called AddProduct, which writes to
     products, the same table the trigger fires on. MySQL forbids that. It
     also read columns products doesn't have and had a typo
     (SET Price - NEW.Price). Call AddProduct directly instead.

   The DROP lines below also remove the old triggers if an earlier version
   of this file was ever loaded. */

USE ecommerce;

DROP TRIGGER IF EXISTS trigger_placeorder;
DROP TRIGGER IF EXISTS trigger_AddProduct;
DROP TRIGGER IF EXISTS AfterInsertRecommendation;

DELIMITER //

CREATE TRIGGER AfterInsertRecommendation
AFTER INSERT ON interaction
FOR EACH ROW
BEGIN
    CALL CalculateRecommendationScore(NEW.User_ID, NEW.Product_ID);
END //

DELIMITER ;
