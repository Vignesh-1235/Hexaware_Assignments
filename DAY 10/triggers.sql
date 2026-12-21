CREATE DATABASE day10;
use day10;
CREATE TABLE accounts (
    account_id INT PRIMARY KEY,
account_type ENUM('Savings','Current') NOT NULL,
    balance DECIMAL(14,2) NOT NULL,
    last_txn_date DATE DEFAULT NULL,
    CONSTRAINT chk_savings CHECK (account_type <> 'Savings' OR balance >= 0)
) ENGINE=InnoDB;

CREATE TABLE account_transaction (
    txn_id INT PRIMARY KEY,
    account_id INT NOT NULL,
    amount DECIMAL(14,2) NOT NULL CHECK (amount <> 0),
    txn_date DATE NOT NULL,
    INDEX ix_account_date (account_id, txn_date),
    FOREIGN KEY (account_id) REFERENCES accounts(account_id)
) ENGINE=InnoDB;

-- Audit records survive deletion of the source transaction.
CREATE TABLE transaction_audit (
    audit_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    action_type VARCHAR(6) NOT NULL,
    old_txn_id INT, new_txn_id INT,
    old_account INT, new_account INT,
    old_amount DECIMAL(14,2), new_amount DECIMAL(14,2),
    old_date DATE, new_date DATE,
    changed_by VARCHAR(288) NOT NULL,
    changed_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
) ENGINE=InnoDB;
CREATE TABLE balance_audit (
    audit_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    account_id INT NOT NULL,
    old_balance DECIMAL(14,2) NOT NULL,
    new_balance DECIMAL(14,2) NOT NULL,
    changed_by VARCHAR(288) NOT NULL,
    changed_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
) ENGINE=InnoDB;

INSERT INTO accounts (account_id, account_type, balance) VALUES
(101,'Savings',5000),(102,'Savings',3000),(103,'Current',2000),
(104,'Savings',1500),(105,'Savings',400);

DELIMITER $$
CREATE TRIGGER bu_accounts_guard BEFORE UPDATE ON accounts
FOR EACH ROW
BEGIN
    IF NEW.account_type = 'Savings' AND NEW.balance < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Savings balance cannot be negative';
    END IF;
END$$
CREATE TRIGGER au_accounts_balance AFTER UPDATE ON accounts
FOR EACH ROW
BEGIN
    IF OLD.balance <> NEW.balance THEN
        INSERT INTO balance_audit (account_id,old_balance,new_balance,changed_by)
        VALUES (NEW.account_id,OLD.balance,NEW.balance,USER());
    END IF;
END$$

CREATE TRIGGER ai_txn AFTER INSERT ON account_transaction
FOR EACH ROW
BEGIN
    INSERT INTO transaction_audit
        (action_type,new_txn_id,new_account,new_amount,new_date,changed_by)
    VALUES ('INSERT',NEW.txn_id,NEW.account_id,NEW.amount,NEW.txn_date,USER());

    UPDATE accounts
    SET balance = balance + NEW.amount,
        last_txn_date = GREATEST(COALESCE(last_txn_date, NEW.txn_date), NEW.txn_date)
    WHERE account_id = NEW.account_id;
END$$

CREATE TRIGGER au_txn AFTER UPDATE ON account_transaction
FOR EACH ROW
BEGIN
    INSERT INTO transaction_audit
        (action_type,old_txn_id,new_txn_id,old_account,new_account,
         old_amount,new_amount,old_date,new_date,changed_by)
    VALUES ('UPDATE',OLD.txn_id,NEW.txn_id,OLD.account_id,NEW.account_id,
            OLD.amount,NEW.amount,OLD.txn_date,NEW.txn_date,USER());

    -- Apply only the net difference for a correction on the same account.
    -- For a transfer, reverse the old posting and apply the new one.
    UPDATE accounts a
    SET balance = a.balance
            - IF(a.account_id = OLD.account_id, OLD.amount, 0)
            + IF(a.account_id = NEW.account_id, NEW.amount, 0),
        last_txn_date = (SELECT MAX(t.txn_date) FROM account_transaction t
                           WHERE t.account_id = a.account_id)
    WHERE a.account_id IN (OLD.account_id, NEW.account_id);
END$$

CREATE TRIGGER ad_txn AFTER DELETE ON account_transaction
FOR EACH ROW
BEGIN
    INSERT INTO transaction_audit
        (action_type,old_txn_id,old_account,old_amount,old_date,changed_by)
    VALUES ('DELETE',OLD.txn_id,OLD.account_id,OLD.amount,OLD.txn_date,USER());

    UPDATE accounts
    SET balance = balance - OLD.amount,
        last_txn_date = (SELECT MAX(t.txn_date) FROM account_transaction t
                         WHERE t.account_id = OLD.account_id)
    WHERE account_id = OLD.account_id;
END$$
DELIMITER ;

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

