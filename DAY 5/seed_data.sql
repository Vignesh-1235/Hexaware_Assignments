USE bank_db;
INSERT INTO customer (customer_name, address)
VALUES
('Arun', 'Chennai'),
('Priya', 'Madurai'),
('Karthik', 'Coimbatore'),
('Divya', 'Chennai'),
('Ganesh', 'Salem');
INSERT INTO branch (branch_code, branch_name)
VALUES
('BR001', 'Chennai'),
('BR002', 'Madurai'),
('BR003', 'Coimbatore'),
('BR004', 'Salem');
INSERT INTO relationship_manager
(manager_name, branch_id)
VALUES
('Ravi', 1),
('Kumar', 2),
('Suresh', 3),
('Manoj', 4);
INSERT INTO bank_account
(account_number, customer_id, manager_id,
 account_type, balance, opened_date)
VALUES
('ACC1001', 1, 1, 'Savings', 50000, '2026-07-15'),
('ACC1002', 1, 1, 'Current', 75000, '2026-08-10'),
('ACC1003', 2, 2, 'Savings', 30000, '2026-09-05'),
('ACC1004', 3, 3, 'Current', 90000, '2026-08-20'),
('ACC1005', 4, 1, 'Savings', 25000, '2026-10-10'),
('ACC1006', 5, 4, 'Fixed Deposit', 100000, '2026-09-15'),
('ACC1007', 5, 4, 'Savings', 15000, '2026-06-20');
SELECT * FROM bank_account;

UPDATE bank_account
SET balance = 60000
WHERE account_number = 'ACC1001';
SELECT * FROM bank_account
WHERE account_number = 'ACC1001';
DELETE FROM bank_account
WHERE account_number = 'ACC1007';
SELECT * FROM bank_account;
SELECT * FROM bank_account
WHERE balance > 40000
AND opened_date BETWEEN '2026-07-01'
                    AND '2026-09-30';
SELECT * FROM bank_account
WHERE account_type = 'Savings'
OR account_type = 'Current';
SELECT * FROM bank_account
WHERE account_type IN ('Savings', 'Current');
SELECT * FROM bank_account
WHERE balance BETWEEN 30000 AND 90000;
SELECT * FROM bank_account
WHERE account_number LIKE 'ACC%';
SELECT
    a.account_number,
    c.customer_name,
    a.account_type,
    a.balance,
    a.opened_date
FROM bank_account a
JOIN customer c
ON a.customer_id = c.customer_id
WHERE a.balance > 40000
AND a.opened_date BETWEEN '2026-07-01'
                      AND '2026-09-30'
AND a.account_type IN ('Savings', 'Current')
AND (a.account_number LIKE 'ACC%'
     OR c.customer_name LIKE 'A%');
SET @current_quarter_start =
    DATE_ADD(
        MAKEDATE(YEAR(CURDATE()), 1),
        INTERVAL (QUARTER(CURDATE()) - 1) QUARTER
    );

SELECT * FROM bank_account
WHERE balance > 40000
AND opened_date >= DATE_SUB(
    @current_quarter_start, INTERVAL 3 MONTH
)
AND opened_date < @current_quarter_start;
SELECT
    c.customer_name,
    c.address,
    a.account_number,
    a.account_type,
    b.branch_name,
    r.manager_name,
    a.balance
FROM bank_account a
JOIN customer c
ON a.customer_id = c.customer_id
JOIN relationship_manager r
ON a.manager_id = r.manager_id
JOIN branch b
ON r.branch_id = b.branch_id;
ALTER TABLE customer
ADD COLUMN kyc_status VARCHAR(15)
NOT NULL DEFAULT 'Pending';
DESC customer;
UPDATE customer
SET kyc_status = 'Verified'
WHERE customer_id = 1;
SELECT * FROM customer;
ALTER TABLE bank_account
RENAME TO accounts;
SHOW TABLES;
ALTER TABLE accounts
DROP CHECK chk_account_type;
SHOW CREATE TABLE accounts;
ALTER TABLE accounts
ADD CONSTRAINT chk_account_type
CHECK (account_type IN
    ('Savings', 'Current', 'Fixed Deposit'));
