-- =============================================================================
-- Formula 1 Performance Analysis -- Data Loading
-- =============================================================================
-- Imports Ergast CSV data into the relational schema created by create_tables.sql.
-- Two variants are provided: MySQL (LOAD DATA) and PostgreSQL (COPY).
-- Adjust file paths to match your local environment.
-- =============================================================================


-- =============================================================================
-- VARIANT 1: MySQL (LOAD DATA INFILE)
-- =============================================================================
-- NOTE: You may need to set local_infile=1 on both client and server, or use
-- LOAD DATA LOCAL INFILE depending on your MySQL configuration.
-- Adjust '/path/to/' to the absolute path where the CSV files are located.
-- =============================================================================

/*
-- Load circuits
LOAD DATA INFILE '/path/to/circuits.csv'
INTO TABLE circuits
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(circuitId, circuitRef, name, location, country, lat, lng, alt, url);

-- Load status
LOAD DATA INFILE '/path/to/status.csv'
INTO TABLE status
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(statusId, status);

-- Load drivers
LOAD DATA INFILE '/path/to/drivers.csv'
INTO TABLE drivers
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(driverId, driverRef, number, code, forename, surname, dob, nationality, url);

-- Load constructors
LOAD DATA INFILE '/path/to/constructors.csv'
INTO TABLE constructors
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(constructorId, constructorRef, name, nationality, url);

-- Load races
LOAD DATA INFILE '/path/to/races.csv'
INTO TABLE races
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(raceId, year, round, circuitId, name, date, time, url,
 fp1_date, fp1_time, fp2_date, fp2_time, fp3_date, fp3_time,
 quali_date, quali_time, sprint_date, sprint_time);

-- Load results
LOAD DATA INFILE '/path/to/results.csv'
INTO TABLE results
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(resultId, raceId, driverId, constructorId, number, grid, position,
 positionText, positionOrder, points, laps, time, milliseconds,
 fastestLap, rank, fastestLapTime, fastestLapSpeed, statusId);
*/


-- =============================================================================
-- VARIANT 2: PostgreSQL (COPY)
-- =============================================================================
-- NOTE: COPY requires superuser privileges or the file must be readable by the
-- server process. Use \copy in psql for client-side loading without superuser.
-- Adjust '/path/to/' to the absolute path where the CSV files are located.
-- =============================================================================

-- Load circuits
COPY circuits (circuitId, circuitRef, name, location, country, lat, lng, alt, url)
FROM '/path/to/circuits.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- Load status
COPY status (statusId, status)
FROM '/path/to/status.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- Load drivers
COPY drivers (driverId, driverRef, number, code, forename, surname, dob, nationality, url)
FROM '/path/to/drivers.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- Load constructors
COPY constructors (constructorId, constructorRef, name, nationality, url)
FROM '/path/to/constructors.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- Load races
COPY races (raceId, year, round, circuitId, name, date, time, url,
            fp1_date, fp1_time, fp2_date, fp2_time, fp3_date, fp3_time,
            quali_date, quali_time, sprint_date, sprint_time)
FROM '/path/to/races.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- Load results
COPY results (resultId, raceId, driverId, constructorId, number, grid, position,
              positionText, positionOrder, points, laps, time, milliseconds,
              fastestLap, rank, fastestLapTime, fastestLapSpeed, statusId)
FROM '/path/to/results.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');


-- =============================================================================
-- Verification: Row counts after loading
-- =============================================================================
SELECT 'circuits'     AS table_name, COUNT(*) AS row_count FROM circuits
UNION ALL
SELECT 'status',       COUNT(*) FROM status
UNION ALL
SELECT 'drivers',      COUNT(*) FROM drivers
UNION ALL
SELECT 'constructors', COUNT(*) FROM constructors
UNION ALL
SELECT 'races',        COUNT(*) FROM races
UNION ALL
SELECT 'results',      COUNT(*) FROM results;
