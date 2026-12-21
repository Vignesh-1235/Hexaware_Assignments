DELIMITER $$
CREATE PROCEDURE sp_place_order(
    IN p_customer VARCHAR(80),
    IN p_items JSON,
    OUT p_order_no INT
)
BEGIN
    DECLARE i INT DEFAULT 0;
    DECLARE item JSON;
    DECLARE v_id INT;
    DECLARE v_qty INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    IF p_customer IS NULL OR TRIM(p_customer) = ''
       OR p_items IS NULL OR JSON_TYPE(p_items) <> 'ARRAY'
       OR JSON_LENGTH(p_items) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Customer and items required';
    END IF;

    INSERT INTO orders (customer_name) VALUES (TRIM(p_customer));
    SET p_order_no = LAST_INSERT_ID();

    WHILE i < JSON_LENGTH(p_items) DO
        SET item = JSON_EXTRACT(p_items, CONCAT('$[', i, ']'));
        IF NOT (JSON_TYPE(JSON_EXTRACT(item,'$.product_id')) <=> 'INTEGER')
           OR NOT (JSON_TYPE(JSON_EXTRACT(item,'$.qty')) <=> 'INTEGER') THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Integer product_id and qty required';
        END IF;
        SET v_id = JSON_UNQUOTE(JSON_EXTRACT(item,'$.product_id'));
        SET v_qty = JSON_UNQUOTE(JSON_EXTRACT(item,'$.qty'));
        IF v_id <= 0 OR v_qty <= 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Product ID and quantity must be positive';
        END IF;

        -- One conditional update checks and reserves stock under the same row lock.
        UPDATE products SET stock = stock - v_qty
        WHERE product_id = v_id AND stock >= v_qty;
        IF ROW_COUNT() = 0 THEN
            IF NOT EXISTS (SELECT 1 FROM products WHERE product_id = v_id) THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Product not found';
            END IF;
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Insufficient stock';
        END IF;

        INSERT INTO order_lines (order_no, product_id, quantity, unit_price)
        SELECT p_order_no, product_id, v_qty, selling_price
        FROM products WHERE product_id = v_id;
        SET i = i + 1;
    END WHILE;
    COMMIT;
END$$
CREATE FUNCTION fn_order_total_with_tax(
    p_order_no INT, p_tax_pct DECIMAL(5,2)
)
RETURNS DECIMAL(24,2)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_subtotal DECIMAL(22,2);
    IF p_tax_pct IS NULL OR p_tax_pct < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid tax percentage';
    END IF;
    SELECT SUM(quantity * unit_price) INTO v_subtotal
    FROM order_lines WHERE order_no = p_order_no;
    RETURN ROUND(v_subtotal * (1 + p_tax_pct / 100), 2);
END$$
DELIMITER ;

SET @order_no = NULL;
CALL sp_place_order('Divya',
    '[{"product_id":1,"qty":2},{"product_id":2,"qty":1}]', @order_no);
SELECT @order_no AS order_no;
SELECT * FROM order_lines WHERE order_no = @order_no ORDER BY product_id;
SELECT product_id, product_name, stock FROM products ORDER BY product_id;

SELECT order_no, customer_name, subtotal,
       fn_order_total_with_tax(order_no, 18) AS total_with_tax
FROM vw_order_summary ORDER BY order_no;