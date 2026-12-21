CREATE DATABASE day8_booking;
USE day8_booking;
CREATE TABLE seats (
    flight_id INT NOT NULL,
    seat_no VARCHAR(5) NOT NULL,
    seat_status ENUM('Available','Booked') NOT NULL DEFAULT 'Available',
    PRIMARY KEY (flight_id, seat_no)
) ENGINE=InnoDB;

CREATE TABLE bookings (
    booking_id INT AUTO_INCREMENT PRIMARY KEY,
    flight_id INT NOT NULL,
    seat_no VARCHAR(5) NOT NULL,
    passenger_name VARCHAR(80) NOT NULL,
    fare DECIMAL(10,2) NOT NULL CHECK (fare >= 0),
    UNIQUE (flight_id, seat_no),
    FOREIGN KEY (flight_id, seat_no) REFERENCES seats(flight_id, seat_no)
) ENGINE=InnoDB;

INSERT INTO seats (flight_id, seat_no) VALUES
(101,'1A'), (101,'1B'), (101,'1C'), (101,'1D'),
(102,'1A'), (102,'1B'), (102,'1C'), (103,'2A');

DELIMITER $$
CREATE PROCEDURE book_seat(
    IN p_flight INT, IN p_seat VARCHAR(5),
    IN p_name VARCHAR(80), IN p_fare DECIMAL(10,2)
)
BEGIN
    DECLARE v_status VARCHAR(12) DEFAULT NULL;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    SELECT seat_status INTO v_status
    FROM seats
    WHERE flight_id = p_flight AND seat_no = p_seat
    FOR UPDATE;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Seat not found';
    ELSEIF v_status <> 'Available' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Seat already booked';
    END IF;

    INSERT INTO bookings (flight_id, seat_no, passenger_name, fare)
    VALUES (p_flight, p_seat, p_name, p_fare);

    UPDATE seats SET seat_status = 'Booked'
    WHERE flight_id = p_flight AND seat_no = p_seat;

    COMMIT;
END$$
DELIMITER ;
CALL book_seat(101,'1A','Arun',8000);
CALL book_seat(101,'1B','Priya',7000);
CALL book_seat(101,'1C','Kavin',7000);
CALL book_seat(101,'1D','Meena',5000);
CALL book_seat(102,'1A','Ravi',6000);
CALL book_seat(102,'1B','Divya',5000);
CALL book_seat(102,'1C','Ajay',4000);
-- 1. Fare rank per flight. Keep the tie-breaker outside both ranking windows.
SELECT flight_id, passenger_name, fare,
       RANK() OVER (PARTITION BY flight_id ORDER BY fare DESC) AS fare_rank,
       DENSE_RANK() OVER (PARTITION BY flight_id ORDER BY fare DESC) AS dense_pos
FROM bookings
ORDER BY flight_id, fare DESC, booking_id;

-- 2. Accumulate revenue in descending fare order, one booking at a time.
WITH ranked AS (
    SELECT booking_id, flight_id, passenger_name, fare,
           RANK() OVER (PARTITION BY flight_id ORDER BY fare DESC) AS fare_rank,
           DENSE_RANK() OVER (PARTITION BY flight_id ORDER BY fare DESC) AS dense_pos
    FROM bookings
)
SELECT flight_id, passenger_name, fare, fare_rank, dense_pos,
       SUM(fare) OVER (
           PARTITION BY flight_id
           ORDER BY fare DESC, booking_id
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_revenue
FROM ranked
ORDER BY flight_id, fare DESC, booking_id;

-- 3. Compare the actual fare to the unrounded mean of its own flight.
SELECT b.flight_id, b.passenger_name, b.fare
FROM bookings b
WHERE b.fare > (
    SELECT AVG(x.fare)
    FROM bookings x
    WHERE x.flight_id = b.flight_id
)
ORDER BY b.flight_id, b.fare DESC, b.booking_id;