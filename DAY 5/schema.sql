CREATE DATABASE bank_db;

USE bank_db;
CREATE TABLE customer (
    customer_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_name VARCHAR(100) NOT NULL,
    address VARCHAR(255) NOT NULL
);
CREATE TABLE branch (
    branch_id INT AUTO_INCREMENT PRIMARY KEY,
    branch_code VARCHAR(10) NOT NULL UNIQUE,
    branch_name VARCHAR(100) NOT NULL
);
CREATE TABLE relationship_manager (
    manager_id INT AUTO_INCREMENT PRIMARY KEY,
    manager_name VARCHAR(100) NOT NULL,
    branch_id INT NOT NULL,

    FOREIGN KEY (branch_id)
        REFERENCES branch(branch_id)
);
CREATE TABLE bank_account (
    account_id INT AUTO_INCREMENT PRIMARY KEY,
    account_number VARCHAR(20) NOT NULL UNIQUE,
    customer_id INT NOT NULL,
    manager_id INT NOT NULL,
    account_type VARCHAR(20) NOT NULL,
    balance DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    opened_date DATE NOT NULL,

    FOREIGN KEY (customer_id)
        REFERENCES customer(customer_id),

    FOREIGN KEY (manager_id)
        REFERENCES relationship_manager(manager_id),

    CONSTRAINT chk_balance
        CHECK (balance >= 0),

    CONSTRAINT chk_account_type
        CHECK (account_type IN
            ('Savings', 'Current', 'Fixed Deposit'))
);

CREATE TABLE test_account (
    id INT AUTO_INCREMENT PRIMARY KEY,
    account_name VARCHAR(50)
) ENGINE = InnoDB;
INSERT INTO test_account (account_name)
VALUES ('Arun'), ('Priya'), ('Karthik');

SELECT * FROM test_account;
START TRANSACTION;

DELETE FROM test_account WHERE id > 0;

SELECT * FROM test_account;

ROLLBACK;

SELECT * FROM test_account;
DELETE FROM test_account WHERE id > 0;

INSERT INTO test_account (account_name)
VALUES ('Divya');

SELECT * FROM test_account;
START TRANSACTION;

TRUNCATE TABLE test_account;

ROLLBACK;

SELECT * FROM test_account;
INSERT INTO test_account (account_name)
VALUES ('Ravi');

SELECT * FROM test_account;
START TRANSACTION;

DROP TABLE test_account;

ROLLBACK;

SHOW TABLES LIKE 'test_account';