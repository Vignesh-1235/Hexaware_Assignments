CREATE TABLE products (
    product_id INT PRIMARY KEY,
    product_name VARCHAR(60) NOT NULL,
    selling_price DECIMAL(10,2) NOT NULL CHECK (selling_price >= 0),
    cost_price DECIMAL(10,2) NOT NULL,
    supplier VARCHAR(60) NOT NULL,
    stock INT NOT NULL CHECK (stock >= 0)
) ENGINE=InnoDB;

CREATE TABLE orders (
    order_no INT AUTO_INCREMENT PRIMARY KEY,
    customer_name VARCHAR(80) NOT NULL,
    ordered_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    order_status ENUM('Pending','Shipped','Cancelled') NOT NULL DEFAULT 'Pending'
) ENGINE=InnoDB;

CREATE TABLE order_lines (
    order_no INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    unit_price DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (order_no, product_id),
    FOREIGN KEY (order_no) REFERENCES orders(order_no),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
) ENGINE=InnoDB;
CREATE TABLE follow_ups (
    order_no INT PRIMARY KEY,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    note VARCHAR(100) NOT NULL,
    FOREIGN KEY (order_no) REFERENCES orders(order_no)
) ENGINE=InnoDB;

INSERT INTO products VALUES
(1,'Keyboard',1000,700,'ABC Traders',20),
(2,'Mouse',500,300,'Tech Store',6),
(3,'USB Cable',200,100,'City Supply',8);

INSERT INTO orders (order_no,customer_name,ordered_at,order_status) VALUES
(101,'Arun',NOW() - INTERVAL 6 DAY,'Pending'),
(102,'Priya',NOW() - INTERVAL 4 DAY,'Pending'),
(103,'Kavin',NOW() - INTERVAL 2 DAY,'Pending'),
(104,'Meena',NOW() - INTERVAL 7 DAY,'Shipped');

INSERT INTO order_lines VALUES
(101,1,1,1000),(101,2,1,500),(102,3,2,200),
(103,2,1,500),(104,1,2,1000);
CREATE VIEW vw_order_summary AS
SELECT o.order_no, o.customer_name, o.order_status,
       SUM(l.quantity * l.unit_price) AS subtotal
FROM orders o
JOIN order_lines l ON l.order_no = o.order_no
GROUP BY o.order_no, o.customer_name, o.order_status;

CREATE VIEW vw_low_stock AS
SELECT product_id, product_name, stock
FROM products
WHERE stock < 10
WITH CHECK OPTION;

SELECT * FROM vw_order_summary ORDER BY order_no;
SELECT * FROM vw_low_stock ORDER BY product_id;

-- Valid change. Roll it back so the initial stock stays reproducible.
START TRANSACTION;
UPDATE vw_low_stock SET stock = 7 WHERE product_id = 2;
SELECT * FROM vw_low_stock WHERE product_id = 2;
ROLLBACK;