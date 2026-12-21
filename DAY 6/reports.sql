CREATE DATABASE retail_sales;
USE retail_sales;
CREATE TEMPORARY TABLE customers (
    customer_id INT PRIMARY KEY, first_name VARCHAR(30),
    last_name VARCHAR(30), city VARCHAR(40)
);
CREATE TEMPORARY TABLE products (
    product_id INT PRIMARY KEY, product_name VARCHAR(40), category VARCHAR(40)
);
CREATE TEMPORARY TABLE orders (
    order_id INT PRIMARY KEY, customer_id INT, order_date DATE
);
CREATE TEMPORARY TABLE order_items (
    order_id INT, product_id INT, quantity INT, unit_price DECIMAL(10,2),
    PRIMARY KEY (order_id, product_id)
);
CREATE TEMPORARY TABLE payments (
    payment_id INT PRIMARY KEY, order_id INT UNIQUE, amount DECIMAL(10,2)
);

INSERT INTO customers VALUES
(1,'Arun','Kumar','Chennai'), (2,'Priya','Ravi','Madurai'),
(3,'Meena','Raj','Chennai'), (4,'Kavin','Das','Coimbatore');
INSERT INTO products VALUES
(1,'Keyboard','Electronics'), (2,'Mouse','Electronics'),
(3,'Backpack','Bags'), (4,'Notebook','Stationery'),
(5,'Pen','Stationery'), (6,'Pouch','Bags');
INSERT INTO orders VALUES
(101,1,'2026-01-05'), (102,2,'2026-01-05'), (103,1,'2026-01-18'),
(104,1,'2026-02-02'), (105,3,'2026-02-02'), (106,1,'2026-02-10');
INSERT INTO order_items VALUES
(101,1,1,1000), (101,2,1,500), (102,3,1,1200),
(103,4,3,100), (104,1,2,1000), (105,2,2,500),
(105,5,5,20), (106,6,1,50);
INSERT INTO payments VALUES
(1,101,1500), (2,102,1200), (3,104,2000), (4,105,1100);

-- 1. Top five products by revenue
SELECT p.product_name, ROUND(SUM(i.quantity * i.unit_price), 2) AS revenue
FROM order_items i
JOIN products p ON p.product_id = i.product_id
GROUP BY p.product_id, p.product_name
ORDER BY revenue DESC, p.product_id
LIMIT 5;

-- 2. Month-wise sales
SELECT DATE_FORMAT(o.order_date, '%Y-%m') AS sales_month,
       ROUND(SUM(i.quantity * i.unit_price), 2) AS sales
FROM orders o
JOIN order_items i ON i.order_id = o.order_id
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY sales_month;

-- 3. Customers with more than three orders in 2026
SELECT CONCAT(c.first_name, ' ', c.last_name) AS customer,
       COUNT(*) AS order_count
FROM customers c
JOIN orders o ON o.customer_id = c.customer_id
WHERE o.order_date >= '2026-01-01' AND o.order_date < '2027-01-01'
GROUP BY c.customer_id, c.first_name, c.last_name
HAVING COUNT(*) > 3
ORDER BY order_count DESC, c.customer_id;

-- 4. Average basket value per city
WITH baskets AS (
    SELECT order_id, SUM(quantity * unit_price) AS total
    FROM order_items
    GROUP BY order_id
)
SELECT UPPER(c.city) AS city_name, ROUND(AVG(b.total), 2) AS avg_basket
FROM baskets b
JOIN orders o ON o.order_id = b.order_id
JOIN customers c ON c.customer_id = o.customer_id
GROUP BY UPPER(c.city)
ORDER BY city_name;

-- 5. Orders without payment as of 28 February 2026
SELECT o.order_id, DATE_FORMAT(o.order_date, '%d-%m-%Y') AS ordered_on,
       DATEDIFF('2026-02-28', o.order_date) AS days_unpaid
FROM orders o
LEFT JOIN payments p ON p.order_id = o.order_id
WHERE p.payment_id IS NULL AND o.order_date <= '2026-02-28'
ORDER BY o.order_id;

-- 6. Customers with no orders
SELECT c.customer_id, CONCAT(c.first_name, ' ', c.last_name) AS customer
FROM customers c
LEFT JOIN orders o ON o.customer_id = c.customer_id
WHERE o.order_id IS NULL
ORDER BY c.customer_id;

-- 7. Revenue share by product category
WITH totals AS (
    SELECT p.category, SUM(i.quantity * i.unit_price) AS revenue
    FROM products p
    JOIN order_items i ON i.product_id = p.product_id
    GROUP BY p.category
)
SELECT category, revenue,
       ROUND(100.0 * revenue / NULLIF(SUM(revenue) OVER (), 0), 2) AS share_pct
FROM totals
ORDER BY revenue DESC, category;

-- 8. Day with the highest sales (earliest date wins a tie)
SELECT o.order_date, ROUND(SUM(i.quantity * i.unit_price), 2) AS sales
FROM orders o
JOIN order_items i ON i.order_id = o.order_id
GROUP BY o.order_date
ORDER BY sales DESC, o.order_date
LIMIT 1;

-- 9. NULL behaviour in aggregate functions
SELECT COUNT(*) AS all_rows, COUNT(p.amount) AS known_amounts,
       SUM(p.amount) AS total_paid, ROUND(AVG(p.amount), 2) AS avg_paid
FROM orders o
LEFT JOIN payments p ON p.order_id = o.order_id;