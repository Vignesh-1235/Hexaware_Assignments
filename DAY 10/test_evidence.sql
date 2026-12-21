START TRANSACTION;
INSERT INTO account_transaction VALUES (1,101,500,'2026-12-10');
SELECT account_id,balance,last_txn_date FROM accounts WHERE account_id=101;
-- 5500.00 | 2026-12-10
UPDATE account_transaction SET amount=700,txn_date='2026-12-12' WHERE txn_id=1;
SELECT account_id,balance,last_txn_date FROM accounts WHERE account_id=101;
-- 5700.00 | 2026-12-12
DELETE FROM account_transaction WHERE txn_id=1;
SELECT account_id,balance,last_txn_date FROM accounts WHERE account_id=101;
-- 5000.00 | NULL
SELECT action_type,old_amount,new_amount,old_date,new_date
FROM transaction_audit ORDER BY audit_id;
SELECT account_id,old_balance,new_balance FROM balance_audit ORDER BY audit_id;
ROLLBACK;

-- 2. Backdated insert, latest-date correction, account reassignment and deletion.
START TRANSACTION;
INSERT INTO account_transaction VALUES (2,101,100,'2026-12-12');
INSERT INTO account_transaction VALUES (3,101,200,'2026-12-08');
SELECT last_txn_date FROM accounts WHERE account_id=101; -- Dec 12
UPDATE account_transaction SET txn_date='2026-12-05' WHERE txn_id=2;
SELECT last_txn_date FROM accounts WHERE account_id=101; -- Dec 8
UPDATE account_transaction SET account_id=102 WHERE txn_id=3;
SELECT account_id,balance,last_txn_date FROM accounts WHERE account_id IN (101,102)
ORDER BY account_id; -- 101: 5100 Dec 5, 102: 3200 Dec 8
DELETE FROM account_transaction WHERE txn_id=3;
SELECT account_id,balance,last_txn_date FROM accounts WHERE account_id=102;
ROLLBACK;

-- 3. Catch only the expected business exception so execution continues.
-- The earlier +100 is deliberately separate from the five-row statement.
DELIMITER $$
CREATE PROCEDURE test_five_accounts()
BEGIN
    DECLARE v_message VARCHAR(128) DEFAULT 'No error';
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;
    START TRANSACTION;
    UPDATE accounts SET balance=balance+100 WHERE account_id=101;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
            GET DIAGNOSTICS CONDITION 1 v_message = MESSAGE_TEXT;
        UPDATE accounts SET balance=balance-500
        WHERE account_id BETWEEN 101 AND 105
        ORDER BY account_id;
    END;
    SELECT v_message AS guard_message;
    SELECT account_id, balance FROM accounts ORDER BY account_id;
    -- Expected 5100, 3000, 2000, 1500, 400. Only the earlier credit remains.
    SELECT COUNT(*) AS surviving_balance_audits FROM balance_audit; -- 1
    ROLLBACK;
    SELECT account_id, balance FROM accounts ORDER BY account_id;
    -- Expected 5000, 3000, 2000, 1500, 400.
    SELECT COUNT(*) AS audits_after_rollback FROM balance_audit; -- 0
    END$$
DELIMITER ;
CALL test_five_accounts();
DROP PROCEDURE test_five_accounts;

-- 4. Boundary: a withdrawal to exactly zero is permitted.
START TRANSACTION;
INSERT INTO account_transaction VALUES (4,105,-400,'2026-12-14');
SELECT balance FROM accounts WHERE account_id=105; -- 0.00
ROLLBACK;
