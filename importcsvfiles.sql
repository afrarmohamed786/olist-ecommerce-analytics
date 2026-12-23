USE olist_ecommerce;

-- Enable local file loading
SET GLOBAL local_infile = 1;




-- 4. Category Translation Table
DROP TABLE IF EXISTS product_category_name_translation;
CREATE TABLE product_category_name_translation (
    product_category_name VARCHAR(100),
    product_category_name_english VARCHAR(100)
);

LOAD DATA LOCAL INFILE 'C:/Users/MOHAMED AFRAR/Desktop/My works/Portfollio projects/1/Olist_Portfolio_ProjectRaw_Data/product_category_name_translation.csv'
INTO TABLE product_category_name_translation
FIELDS TERMINATED BY ',' 
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;


-- 5. Reviews Table (Handles multiline comments)
DROP TABLE IF EXISTS olist_order_reviews_dataset;
CREATE TABLE olist_order_reviews_dataset (
    review_id VARCHAR(50),
    order_id VARCHAR(50),
    review_score INT,
    review_comment_title TEXT,
    review_comment_message TEXT,
    review_creation_date VARCHAR(50),
    review_answer_timestamp VARCHAR(50)
);

LOAD DATA LOCAL INFILE 'C:/Users/MOHAMED AFRAR/Desktop/My works/Portfollio projects/1/Olist_Portfolio_ProjectRaw_Data/olist_order_reviews_dataset.csv'
INTO TABLE olist_order_reviews_dataset
FIELDS TERMINATED BY ',' 
ENCLOSED BY '"'
ESCAPED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;


-- 6.Customer Table
DROP TABLE IF exists olist_customers_dataset;
CREATE TABLE olist_customers_dataset(
	customer_id  VARCHAR(50),
    customer_unique_id VARCHAR(50),
    customer_zip_code_prefix INT,
    customer_city VARCHAR(50),
    customer_state VARCHAR(50)
);

LOAD DATA LOCAL INFILE 'C:/Users/MOHAMED AFRAR/Desktop/My works/Portfollio projects/1/Olist_Portfolio_ProjectRaw_Data/olist_customers_dataset.csv'
INTO TABLE olist_order_reviews_dataset
FIELDS TERMINATED BY ',' 
ENCLOSED BY '"'
ESCAPED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;

-- 6. Customer Table Setup & Ingestion
DROP TABLE IF EXISTS olist_customers_dataset;
CREATE TABLE olist_customers_dataset(
	customer_id VARCHAR(50),
    customer_unique_id VARCHAR(50),
    customer_zip_code_prefix INT,
    customer_city VARCHAR(50),
    customer_state VARCHAR(50)
);

LOAD DATA LOCAL INFILE 'C:/Users/MOHAMED AFRAR/Desktop/My works/Portfollio projects/1/Olist_Portfolio_ProjectRaw_Data/olist_customers_dataset.csv'
INTO TABLE olist_customers_dataset
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' 
ENCLOSED BY '"'
ESCAPED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

SELECT COUNT(*) FROM olist_customers_dataset;






