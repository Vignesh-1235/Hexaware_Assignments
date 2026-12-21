DELIMITER $$
CREATE PROCEDURE sp_follow_up_cursor()
BEGIN
    DECLARE done BOOLEAN DEFAULT FALSE;
    DECLARE v_order_no INT;
    DECLARE pending_orders CURSOR FOR
        SELECT order_no FROM orders
        WHERE order_status = 'Pending'
          AND ordered_at < NOW() - INTERVAL 3 DAY
        ORDER BY order_no;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;

    OPEN pending_orders;
    read_loop: LOOP
        FETCH pending_orders INTO v_order_no;
        IF done THEN
            LEAVE read_loop;
        END IF;
        INSERT INTO follow_ups (order_no, note)
        VALUES (v_order_no, 'Pending for more than three days')
        ON DUPLICATE KEY UPDATE note = follow_ups.note;
    END LOOP;
    CLOSE pending_orders;
END$$
DELIMITER ;
START TRANSACTION;
CALL sp_follow_up_cursor();
SELECT order_no, note FROM follow_ups ORDER BY order_no;
ROLLBACK;

-- Equivalent set-based implementation. Retain this result.
START TRANSACTION;
INSERT INTO follow_ups (order_no, note)
SELECT o.order_no, 'Pending for more than three days'
FROM orders o
WHERE o.order_status = 'Pending'
  AND o.ordered_at < NOW() - INTERVAL 3 DAY
ON DUPLICATE KEY UPDATE note = follow_ups.note;
COMMIT;
SELECT order_no, note FROM follow_ups ORDER BY order_no;