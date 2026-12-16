/* schema.sql: creates the database and the eight tables.
   Column names match the CSV headers. Table names are lowercase, because
   MySQL on Linux treats table names as case-sensitive and the queries use
   lowercase. Running this again drops and recreates everything.

   Run order: schema.sql, load_data.sql, Stored procedures.sql, P1.sql,
   Triggers.sql, then test_procedures.sql (see the README). */

DROP DATABASE IF EXISTS ecommerce;
CREATE DATABASE ecommerce;
USE ecommerce;

CREATE TABLE category (
    Category_ID   INT PRIMARY KEY,
    CategoryName  VARCHAR(100) NOT NULL
);

CREATE TABLE brands (
    BrandName  VARCHAR(100) NOT NULL,
    Brand_ID   INT PRIMARY KEY
);

CREATE TABLE customer (
    CustomerID  INT PRIMARY KEY,
    Name        VARCHAR(100) NOT NULL,
    Email       VARCHAR(255),
    Age         INT,
    Gender      VARCHAR(20),
    Address     VARCHAR(255)
);

CREATE TABLE products (
    Product_ID   INT PRIMARY KEY,
    ProductName  VARCHAR(255) NOT NULL,
    Category_ID  INT NOT NULL,
    Brand_ID     INT NOT NULL,
    Price        DECIMAL(10,2) NOT NULL,
    Inventory    INT NOT NULL,
    FOREIGN KEY (Category_ID) REFERENCES category (Category_ID),
    FOREIGN KEY (Brand_ID)    REFERENCES brands (Brand_ID)
);

-- Order_ID counts on from the sample orders. Price is the line total
-- (quantity x unit price). PlaceOrder fills it; the sample orders leave it empty.
CREATE TABLE orders (
    Order_ID    INT AUTO_INCREMENT PRIMARY KEY,
    User_ID     INT NOT NULL,
    Product_ID  INT NOT NULL,
    Quantity    INT NOT NULL,
    Order_Date  DATE NOT NULL,
    Price       DECIMAL(10,2) NULL,
    FOREIGN KEY (User_ID)    REFERENCES customer (CustomerID),
    FOREIGN KEY (Product_ID) REFERENCES products (Product_ID)
);

-- Interaction_ID here is the id of the interaction type (1 to 5).
CREATE TABLE interaction_type (
    InteractionName  VARCHAR(100) NOT NULL,
    Interaction_ID   INT PRIMARY KEY,
    Weightage        DECIMAL(3,2) NOT NULL
);

CREATE TABLE interaction (
    Interaction_ID       INT PRIMARY KEY,
    User_ID              INT NOT NULL,
    Product_ID           INT NOT NULL,
    Interaction_Type_ID  INT NOT NULL,
    i_date               DATETIME NOT NULL,
    FOREIGN KEY (User_ID)             REFERENCES customer (CustomerID),
    FOREIGN KEY (Product_ID)          REFERENCES products (Product_ID),
    FOREIGN KEY (Interaction_Type_ID) REFERENCES interaction_type (Interaction_ID)
);

-- One row per customer and product. Interaction_ID is that pair's latest
-- interaction, and Recommendation_Score is the average weight of all of them.
CREATE TABLE recommendation (
    Interaction_ID        INT NOT NULL,
    User_ID               INT NOT NULL,
    Product_ID            INT NOT NULL,
    Recommendation_Score  DECIMAL(5,2) NOT NULL,
    PRIMARY KEY (User_ID, Product_ID),
    FOREIGN KEY (Interaction_ID) REFERENCES interaction (Interaction_ID),
    FOREIGN KEY (User_ID)        REFERENCES customer (CustomerID),
    FOREIGN KEY (Product_ID)     REFERENCES products (Product_ID)
);
