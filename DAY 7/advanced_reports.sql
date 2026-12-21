CREATE DATABASE day_7Assignment;
use day_7Assignment;
CREATE TABLE customers (
    customer_id INT PRIMARY KEY, customer_name VARCHAR(60) NOT NULL
);
CREATE TABLE branches (
    branch_id INT PRIMARY KEY, branch_name VARCHAR(60) NOT NULL
);
CREATE TABLE loans (
    loan_id INT PRIMARY KEY, customer_id INT NOT NULL, branch_id INT NOT NULL,
    outstanding DECIMAL(12,2) NOT NULL CHECK (outstanding >= 0),
    overdue_instalments INT NOT NULL CHECK (overdue_instalments >= 0),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id)
);
CREATE TABLE repayments (
    payment_id INT PRIMARY KEY, loan_id INT NOT NULL, paid_on DATE NOT NULL,
    amount DECIMAL(12,2) NOT NULL CHECK (amount > 0),
    FOREIGN KEY (loan_id) REFERENCES loans(loan_id)
);
CREATE TABLE guarantors (
    loan_id INT, customer_id INT, PRIMARY KEY (loan_id, customer_id),
    FOREIGN KEY (loan_id) REFERENCES loans(loan_id),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);
INSERT INTO customers VALUES
(1,'Arun'), (2,'Priya'), (3,'Kavin'), (4,'Meena'), (5,'Ravi');
INSERT INTO branches VALUES
(1,'Chennai'), (2,'Madurai'), (3,'Salem'), (4,'Trichy');
INSERT INTO loans VALUES
(101,1,1,80000,4), (102,1,1,40000,0), (103,2,1,60000,3),
(104,1,2,30000,0), (105,3,2,90000,5), (106,4,3,40000,0);
INSERT INTO guarantors VALUES (101,2), (103,5), (105,4);
INSERT INTO repayments VALUES
(1,101,DATE_SUB(CURDATE(), INTERVAL 10 DAY),5000),
(2,101,DATE_SUB(CURDATE(), INTERVAL 80 DAY),3000),
(3,103,DATE_SUB(CURDATE(), INTERVAL 60 DAY),4000),
(4,106,DATE_SUB(CURDATE(), INTERVAL 59 DAY),2000);

-- 1. Join each overdue loan to its borrower.
SELECT l.loan_id, c.customer_name, l.overdue_instalments
FROM loans l
JOIN customers c ON c.customer_id = l.customer_id
WHERE l.overdue_instalments > 3
ORDER BY l.loan_id;

-- 2. Count distinct branches to avoid counting repeat loans twice.
SELECT c.customer_name, COUNT(DISTINCT l.branch_id) AS branch_count
FROM customers c
JOIN loans l ON l.customer_id = c.customer_id
GROUP BY c.customer_id, c.customer_name
HAVING COUNT(DISTINCT l.branch_id) > 1;

SELECT DISTINCT c.customer_id, c.customer_name
FROM loans secured
JOIN guarantors g ON g.loan_id = secured.loan_id
JOIN loans own_loan ON own_loan.customer_id = g.customer_id
                   AND own_loan.loan_id <> secured.loan_id
JOIN customers c ON c.customer_id = g.customer_id
ORDER BY c.customer_id;

-- 4. Keep unmatched branches using a left join.
SELECT b.branch_id, b.branch_name
FROM branches b
LEFT JOIN loans l ON l.branch_id = b.branch_id
WHERE l.loan_id IS NULL;

-- 5. Correlate the average with the current branch.
WITH exposure AS (
    SELECT branch_id, customer_id, SUM(outstanding) AS total
    FROM loans
    GROUP BY branch_id, customer_id
)
SELECT c.customer_name, b.branch_name, e.total
FROM exposure e
JOIN customers c ON c.customer_id = e.customer_id
JOIN branches b ON b.branch_id = e.branch_id
WHERE e.total > (
    SELECT AVG(x.total)
    FROM exposure x
    WHERE x.branch_id = e.branch_id
)
ORDER BY e.branch_id, e.customer_id;

-- 6. Compute independent branch averages before joining them to borrowers.
WITH exposure AS (
    SELECT branch_id, customer_id, SUM(outstanding) AS total
    FROM loans
    GROUP BY branch_id, customer_id
)
SELECT c.customer_name, b.branch_name, e.total, ROUND(a.mean_total, 2) AS branch_avg
FROM exposure e
JOIN customers c ON c.customer_id = e.customer_id
JOIN branches b ON b.branch_id = e.branch_id
JOIN (
    SELECT branch_id, AVG(total) AS mean_total
    FROM exposure
    GROUP BY branch_id
) a ON a.branch_id = e.branch_id
WHERE e.total > a.mean_total
ORDER BY e.branch_id, e.customer_id;

-- 7. Require a loan and exclude any recent payment across all customer loans.
SELECT c.customer_id, c.customer_name
FROM customers c
WHERE EXISTS (
    SELECT 1 FROM loans l
    WHERE l.customer_id = c.customer_id
    )
AND NOT EXISTS (
    SELECT 1
    FROM loans l
    JOIN repayments r ON r.loan_id = l.loan_id
    WHERE l.customer_id = c.customer_id
      AND r.paid_on BETWEEN DATE_SUB(CURDATE(), INTERVAL 59 DAY)
                        AND CURDATE()
)
ORDER BY c.customer_id;

-- 8. Average one maximum per lending branch, giving each branch equal weight.
SELECT b.branch_name, MAX(l.outstanding) AS highest_loan
FROM branches b
JOIN loans l ON l.branch_id = b.branch_id
GROUP BY b.branch_id, b.branch_name
HAVING MAX(l.outstanding) > (
    SELECT AVG(m.peak)
    FROM (
        SELECT branch_id, MAX(outstanding) AS peak
        FROM loans
        GROUP BY branch_id
    ) m
)
ORDER BY highest_loan DESC;
-- 9. Include branches with no lending and display their totals as zero.
SELECT b.branch_name, COUNT(l.loan_id) AS loan_count,
       COALESCE(SUM(l.outstanding), 0) AS total_outstanding
FROM branches b
LEFT JOIN loans l ON l.branch_id = b.branch_id
GROUP BY b.branch_id, b.branch_name
ORDER BY b.branch_id;

-- 10. Retain every loan, including those with no payment history.
SELECT l.loan_id, COALESCE(SUM(r.amount), 0) AS total_repaid
FROM loans l
LEFT JOIN repayments r ON r.loan_id = l.loan_id
GROUP BY l.loan_id
ORDER BY l.loan_id;