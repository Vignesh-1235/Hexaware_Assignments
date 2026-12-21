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