-- =============================================================================
-- Formula 1 Performance Analysis -- Analytical Queries
-- =============================================================================
-- A collection of SQL queries that mirror the R analysis in analysis.R.
-- Uses the Ergast database schema (drivers, constructors, races, results,
-- status, circuits). Compatible with MySQL 8+ and PostgreSQL 12+.
-- =============================================================================


-- =============================================================================
-- 1. BUILD UNIFIED DRIVER-RACE LEVEL DATASET
-- Joins all tables into a single analytical view, equivalent to the merged
-- f1_data data frame in the R script. Filters to the 2018-2024 era.
-- =============================================================================

CREATE OR REPLACE VIEW v_f1_data AS
SELECT
    r.resultId,
    r.raceId,
    r.driverId,
    r.constructorId,
    r.grid                                                      AS grid_position,
    r.positionOrder                                             AS finish_position,
    r.points,
    r.laps                                                      AS laps_completed,
    r.time                                                      AS race_time,
    r.fastestLap                                                AS fastest_lap,
    r.fastestLapTime,
    r.fastestLapSpeed,
    s.status,
    CONCAT(d.forename, ' ', d.surname)                          AS driver_name,
    d.nationality                                               AS driver_nationality,
    d.dob                                                       AS date_of_birth,
    d.code                                                      AS driver_code,
    ra.year                                                     AS season,
    ra.round,
    ci.name                                                     AS circuit_name,
    ci.country,
    ra.name                                                     AS race_name,
    ra.date                                                     AS race_date,
    c.name                                                      AS constructor_name,
    c.nationality                                               AS constructor_nationality,
    -- Feature engineering
    (r.grid - r.positionOrder)                                  AS position_gain,
    CASE
        WHEN r.positionOrder <= 3 AND s.status = 'Finished' THEN 1
        ELSE 0
    END                                                         AS podium,
    CASE
        WHEN r.positionOrder <= 10 AND s.status = 'Finished' THEN 1
        ELSE 0
    END                                                         AS points_finish,
    CASE
        WHEN s.status != 'Finished' AND s.status != 'Disqualified'
             AND r.positionOrder > 20 THEN 1
        ELSE 0
    END                                                         AS dnf,
    CASE
        WHEN ra.year <= 2021 THEN 'Hybrid Era (2018-2021)'
        ELSE 'Ground Effect Era (2022-2024)'
    END                                                         AS era
FROM results r
    JOIN drivers d       ON r.driverId = d.driverId
    JOIN races ra        ON r.raceId = ra.raceId
    JOIN constructors c  ON r.constructorId = c.constructorId
    JOIN status s        ON r.statusId = s.statusId
    JOIN circuits ci     ON ra.circuitId = ci.circuitId
WHERE ra.year >= 2018;


-- =============================================================================
-- 2. FEATURE ENGINEERING: POSITION GAIN AND PODIUM INDICATOR
-- Standalone query showing derived features for every result row.
-- =============================================================================

SELECT
    r.resultId,
    CONCAT(d.forename, ' ', d.surname) AS driver_name,
    ra.year                            AS season,
    ci.name                            AS circuit_name,
    r.grid                             AS grid_position,
    r.positionOrder                    AS finish_position,
    (r.grid - r.positionOrder)         AS position_gain,
    CASE
        WHEN r.positionOrder <= 3 AND s.status = 'Finished' THEN 'Yes'
        ELSE 'No'
    END AS podium
FROM results r
    JOIN drivers d     ON r.driverId = d.driverId
    JOIN races ra      ON r.raceId = ra.raceId
    JOIN circuits ci   ON ra.circuitId = ci.circuitId
    JOIN status s      ON r.statusId = s.statusId
WHERE ra.year >= 2018
ORDER BY ra.year, ra.round, r.positionOrder;


-- =============================================================================
-- 3. GRID POSITION VS FINISH POSITION CORRELATION BY SEASON
-- Computes Pearson correlation between grid and finish position for each
-- season (excluding DNFs). Uses the statistical formula:
--   r = [N*SUM(xy) - SUM(x)*SUM(y)] /
--       SQRT([N*SUM(x^2) - SUM(x)^2] * [N*SUM(y^2) - SUM(y)^2])
-- =============================================================================

SELECT
    ra.year                                                                AS season,
    COUNT(*)                                                               AS n_results,
    ROUND(
        (COUNT(*) * SUM(r.grid * r.positionOrder)
            - SUM(r.grid) * SUM(r.positionOrder))
        / SQRT(
            (COUNT(*) * SUM(r.grid * r.grid)
                - SUM(r.grid) * SUM(r.grid))
            * (COUNT(*) * SUM(r.positionOrder * r.positionOrder)
                - SUM(r.positionOrder) * SUM(r.positionOrder))
        ), 3)                                                              AS correlation
FROM results r
    JOIN races ra  ON r.raceId = ra.raceId
    JOIN status s  ON r.statusId = s.statusId
WHERE s.status = 'Finished'
  AND ra.year >= 2018
GROUP BY ra.year
ORDER BY ra.year;


-- =============================================================================
-- 4. DRIVER CONSISTENCY: VARIANCE OF FINISHING POSITIONS
-- Lower variance indicates a more consistent driver. Only includes drivers
-- with at least 10 finished races for statistical reliability.
-- =============================================================================

SELECT
    CONCAT(d.forename, ' ', d.surname)                            AS driver_name,
    COUNT(*)                                                      AS races_finished,
    ROUND(AVG(r.positionOrder), 2)                                AS mean_finish_pos,
    ROUND(VAR_POP(r.positionOrder), 2)                            AS var_finish_pos,
    ROUND(STDDEV_POP(r.positionOrder), 2)                         AS sd_finish_pos,
    ROUND(AVG(r.grid - r.positionOrder), 2)                       AS mean_position_gain,
    SUM(CASE WHEN r.positionOrder <= 3 THEN 1 ELSE 0 END)        AS podium_count
FROM results r
    JOIN drivers d  ON r.driverId = d.driverId
    JOIN races ra   ON r.raceId = ra.raceId
    JOIN status s   ON r.statusId = s.statusId
WHERE s.status = 'Finished'
  AND ra.year >= 2018
GROUP BY d.driverId, d.forename, d.surname
HAVING COUNT(*) >= 10
ORDER BY var_finish_pos ASC;


-- =============================================================================
-- 5. CONSTRUCTOR PERFORMANCE: TOTAL POINTS BY CONSTRUCTOR PER SEASON
-- Tracks team competitiveness over time, including average finish position,
-- podium counts, and DNF counts.
-- =============================================================================

SELECT
    c.name                                                         AS constructor_name,
    ra.year                                                        AS season,
    SUM(r.points)                                                  AS total_points,
    ROUND(AVG(r.positionOrder), 2)                                 AS avg_finish_pos,
    SUM(CASE WHEN r.positionOrder <= 3
              AND s.status = 'Finished' THEN 1 ELSE 0 END)        AS podium_count,
    SUM(CASE WHEN s.status != 'Finished'
              AND s.status != 'Disqualified' THEN 1 ELSE 0 END)   AS dnf_count,
    COUNT(DISTINCT r.raceId)                                       AS races
FROM results r
    JOIN constructors c ON r.constructorId = c.constructorId
    JOIN races ra       ON r.raceId = ra.raceId
    JOIN status s       ON r.statusId = s.statusId
WHERE ra.year >= 2018
GROUP BY c.constructorId, c.name, ra.year
ORDER BY ra.year, total_points DESC;


-- =============================================================================
-- 6. TOP PODIUM FINISHERS
-- Ranks drivers by total number of podium finishes across all seasons.
-- =============================================================================

SELECT
    CONCAT(d.forename, ' ', d.surname)                              AS driver_name,
    COUNT(*) AS podium_count,
    SUM(CASE WHEN r.positionOrder = 1 THEN 1 ELSE 0 END)           AS wins,
    SUM(CASE WHEN r.positionOrder = 2 THEN 1 ELSE 0 END)           AS second_places,
    SUM(CASE WHEN r.positionOrder = 3 THEN 1 ELSE 0 END)           AS third_places,
    ROUND(SUM(r.points), 0)                                         AS total_points
FROM results r
    JOIN drivers d  ON r.driverId = d.driverId
    JOIN races ra   ON r.raceId = ra.raceId
    JOIN status s   ON r.statusId = s.statusId
WHERE r.positionOrder <= 3
  AND s.status = 'Finished'
  AND ra.year >= 2018
GROUP BY d.driverId, d.forename, d.surname
ORDER BY podium_count DESC, wins DESC;


-- =============================================================================
-- 7. DNF RATE BY CONSTRUCTOR
-- Shows the retirement rate for each constructor, useful for assessing
-- mechanical reliability. Higher DNF rate suggests reliability issues.
-- =============================================================================

SELECT
    c.name                                                           AS constructor_name,
    COUNT(*)                                                         AS total_entries,
    SUM(CASE WHEN s.status != 'Finished'
              AND s.status != 'Disqualified' THEN 1 ELSE 0 END)     AS dnf_count,
    ROUND(100.0 * SUM(CASE WHEN s.status != 'Finished'
              AND s.status != 'Disqualified' THEN 1 ELSE 0 END)
          / COUNT(*), 2)                                             AS dnf_rate_pct
FROM results r
    JOIN constructors c ON r.constructorId = c.constructorId
    JOIN races ra       ON r.raceId = ra.raceId
    JOIN status s       ON r.statusId = s.statusId
WHERE ra.year >= 2018
GROUP BY c.constructorId, c.name
ORDER BY dnf_rate_pct DESC;


-- =============================================================================
-- 8. AVERAGE POSITION GAIN BY GRID POSITION BUCKET
-- Groups starting positions into buckets (Front Row, Top 5, etc.) and
-- computes the average number of positions gained or lost per bucket.
-- =============================================================================

SELECT
    CASE
        WHEN r.grid <= 2  THEN '1. Front Row (P1-P2)'
        WHEN r.grid <= 5  THEN '2. Top 5 (P3-P5)'
        WHEN r.grid <= 10 THEN '3. Midfield (P6-P10)'
        WHEN r.grid <= 15 THEN '4. Lower Mid (P11-P15)'
        ELSE                    '5. Backmarkers (P16+)'
    END                                                           AS grid_bucket,
    COUNT(*)                                                      AS n_results,
    ROUND(AVG(r.grid - r.positionOrder), 2)                       AS avg_position_gain,
    ROUND(AVG(r.positionOrder), 2)                                AS avg_finish_pos,
    SUM(CASE WHEN r.positionOrder <= 3
              AND s.status = 'Finished' THEN 1 ELSE 0 END)       AS podium_count
FROM results r
    JOIN races ra  ON r.raceId = ra.raceId
    JOIN status s  ON r.statusId = s.statusId
WHERE s.status = 'Finished'
  AND ra.year >= 2018
GROUP BY
    CASE
        WHEN r.grid <= 2  THEN '1. Front Row (P1-P2)'
        WHEN r.grid <= 5  THEN '2. Top 5 (P3-P5)'
        WHEN r.grid <= 10 THEN '3. Midfield (P6-P10)'
        WHEN r.grid <= 15 THEN '4. Lower Mid (P11-P15)'
        ELSE                    '5. Backmarkers (P16+)'
    END
ORDER BY grid_bucket;


-- =============================================================================
-- 9. ERA-BASED ANALYSIS
-- Groups seasons into regulatory eras and compares key metrics between
-- the Hybrid Era (2018-2021) and Ground Effect Era (2022-2024).
-- =============================================================================

SELECT
    CASE
        WHEN ra.year <= 2021 THEN 'Hybrid Era (2018-2021)'
        ELSE                      'Ground Effect Era (2022-2024)'
    END                                                             AS era,
    COUNT(*)                                                        AS total_results,
    COUNT(DISTINCT ra.raceId)                                       AS races,
    ROUND(AVG(r.positionOrder), 2)                                  AS avg_finish_pos,
    ROUND(AVG(r.grid - r.positionOrder), 2)                         AS avg_position_gain,
    ROUND(100.0 * SUM(CASE WHEN s.status != 'Finished'
              AND s.status != 'Disqualified' THEN 1 ELSE 0 END)
          / COUNT(*), 2)                                            AS dnf_rate_pct,
    -- Correlation between grid and finish (Pearson formula)
    ROUND(
        (COUNT(*) * SUM(r.grid * r.positionOrder)
            - SUM(r.grid) * SUM(r.positionOrder))
        / SQRT(
            (COUNT(*) * SUM(r.grid * r.grid)
                - SUM(r.grid) * SUM(r.grid))
            * (COUNT(*) * SUM(r.positionOrder * r.positionOrder)
                - SUM(r.positionOrder) * SUM(r.positionOrder))
        ), 3)                                                       AS grid_finish_corr
FROM results r
    JOIN races ra  ON r.raceId = ra.raceId
    JOIN status s  ON r.statusId = s.statusId
WHERE s.status = 'Finished'
  AND ra.year >= 2018
GROUP BY
    CASE
        WHEN ra.year <= 2021 THEN 'Hybrid Era (2018-2021)'
        ELSE                      'Ground Effect Era (2022-2024)'
    END
ORDER BY era;


-- =============================================================================
-- 10. WINDOW FUNCTIONS: RUNNING AVERAGE FINISH POSITION PER DRIVER
-- Computes a cumulative moving average of finish position for each driver
-- across races in chronological order. Useful for tracking driver form.
-- =============================================================================

SELECT
    CONCAT(d.forename, ' ', d.surname)                              AS driver_name,
    ra.year                                                         AS season,
    ra.round,
    ci.name                                                         AS circuit_name,
    r.grid                                                          AS grid_position,
    r.positionOrder                                                 AS finish_position,
    (r.grid - r.positionOrder)                                      AS position_gain,
    ROUND(
        AVG(r.positionOrder) OVER (
            PARTITION BY r.driverId
            ORDER BY ra.year, ra.round
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ), 2)                                                       AS running_avg_finish,
    ROW_NUMBER() OVER (
        PARTITION BY r.driverId
        ORDER BY ra.year, ra.round
    )                                                               AS career_race_num,
    -- Rolling 5-race average for recent form
    ROUND(
        AVG(r.positionOrder) OVER (
            PARTITION BY r.driverId
            ORDER BY ra.year, ra.round
            ROWS BETWEEN 4 PRECEDING AND CURRENT ROW
        ), 2)                                                       AS rolling_5race_avg
FROM results r
    JOIN drivers d    ON r.driverId = d.driverId
    JOIN races ra     ON r.raceId = ra.raceId
    JOIN circuits ci  ON ra.circuitId = ci.circuitId
    JOIN status s     ON r.statusId = s.statusId
WHERE s.status = 'Finished'
  AND ra.year >= 2018
ORDER BY d.surname, d.forename, ra.year, ra.round;
