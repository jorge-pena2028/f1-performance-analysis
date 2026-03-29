-- =============================================================================
-- Formula 1 Performance Analysis -- Database Schema (DDL)
-- =============================================================================
-- Creates the relational schema matching the Ergast Developer API dataset.
-- Compatible with MySQL 8+ and PostgreSQL 12+.
-- =============================================================================

-- Drop tables in reverse dependency order to avoid foreign key conflicts
DROP TABLE IF EXISTS results;
DROP TABLE IF EXISTS races;
DROP TABLE IF EXISTS constructors;
DROP TABLE IF EXISTS drivers;
DROP TABLE IF EXISTS status;
DROP TABLE IF EXISTS circuits;

-- -----------------------------------------------------------------------------
-- Circuits table
-- Stores circuit information (track name, location, country).
-- -----------------------------------------------------------------------------
CREATE TABLE circuits (
    circuitId    INT           PRIMARY KEY,
    circuitRef   VARCHAR(100)  NOT NULL,
    name         VARCHAR(100)  NOT NULL,
    location     VARCHAR(100),
    country      VARCHAR(50),
    lat          DECIMAL(10,6),
    lng          DECIMAL(10,6),
    alt          INT,
    url          VARCHAR(255)  NOT NULL,

    CONSTRAINT uq_circuits_ref UNIQUE (circuitRef)
);

-- -----------------------------------------------------------------------------
-- Status table
-- Lookup table mapping statusId to a human-readable status string.
-- -----------------------------------------------------------------------------
CREATE TABLE status (
    statusId     INT           PRIMARY KEY,
    status       VARCHAR(50)   NOT NULL
);

-- -----------------------------------------------------------------------------
-- Drivers table
-- Stores biographical information for each driver in the dataset.
-- -----------------------------------------------------------------------------
CREATE TABLE drivers (
    driverId     INT           PRIMARY KEY,
    driverRef    VARCHAR(100)  NOT NULL,
    number       INT,
    code         VARCHAR(3),
    forename     VARCHAR(100)  NOT NULL,
    surname      VARCHAR(100)  NOT NULL,
    dob          DATE,
    nationality  VARCHAR(50),
    url          VARCHAR(255)  NOT NULL,

    CONSTRAINT uq_drivers_ref UNIQUE (driverRef)
);

-- -----------------------------------------------------------------------------
-- Constructors table
-- Team-level information.
-- -----------------------------------------------------------------------------
CREATE TABLE constructors (
    constructorId    INT           PRIMARY KEY,
    constructorRef   VARCHAR(100)  NOT NULL,
    name             VARCHAR(100)  NOT NULL,
    nationality      VARCHAR(50),
    url              VARCHAR(255)  NOT NULL,

    CONSTRAINT uq_constructors_ref UNIQUE (constructorRef)
);

-- -----------------------------------------------------------------------------
-- Races table
-- One row per Grand Prix event, identified by year and round.
-- -----------------------------------------------------------------------------
CREATE TABLE races (
    raceId       INT           PRIMARY KEY,
    year         INT           NOT NULL,
    round        INT           NOT NULL,
    circuitId    INT           NOT NULL,
    name         VARCHAR(100)  NOT NULL,
    date         DATE          NOT NULL,
    time         VARCHAR(20),
    url          VARCHAR(255),
    fp1_date     DATE,
    fp1_time     VARCHAR(20),
    fp2_date     DATE,
    fp2_time     VARCHAR(20),
    fp3_date     DATE,
    fp3_time     VARCHAR(20),
    quali_date   DATE,
    quali_time   VARCHAR(20),
    sprint_date  DATE,
    sprint_time  VARCHAR(20),

    CONSTRAINT fk_races_circuit
        FOREIGN KEY (circuitId) REFERENCES circuits(circuitId),
    CONSTRAINT uq_races_year_round UNIQUE (year, round),
    CONSTRAINT chk_year            CHECK (year >= 1950),
    CONSTRAINT chk_round           CHECK (round > 0)
);

-- -----------------------------------------------------------------------------
-- Results table
-- One row per driver per race. This is the central fact table.
-- Foreign keys reference drivers, races, constructors, and status.
-- -----------------------------------------------------------------------------
CREATE TABLE results (
    resultId          INT             PRIMARY KEY,
    raceId            INT             NOT NULL,
    driverId          INT             NOT NULL,
    constructorId     INT             NOT NULL,
    number            INT,
    grid              INT             NOT NULL,
    position          INT,
    positionText      VARCHAR(10)     NOT NULL,
    positionOrder     INT             NOT NULL,
    points            DECIMAL(5,2)    NOT NULL DEFAULT 0,
    laps              INT,
    time              VARCHAR(30),
    milliseconds      BIGINT,
    fastestLap        INT,
    rank              INT,
    fastestLapTime    VARCHAR(20),
    fastestLapSpeed   VARCHAR(20),
    statusId          INT             NOT NULL,

    CONSTRAINT fk_results_race
        FOREIGN KEY (raceId)          REFERENCES races(raceId),
    CONSTRAINT fk_results_driver
        FOREIGN KEY (driverId)        REFERENCES drivers(driverId),
    CONSTRAINT fk_results_constructor
        FOREIGN KEY (constructorId)   REFERENCES constructors(constructorId),
    CONSTRAINT fk_results_status
        FOREIGN KEY (statusId)        REFERENCES status(statusId),

    CONSTRAINT uq_results_race_driver UNIQUE (raceId, driverId)
);

-- -----------------------------------------------------------------------------
-- Indexes for common query patterns
-- -----------------------------------------------------------------------------
CREATE INDEX idx_results_race_id        ON results (raceId);
CREATE INDEX idx_results_driver_id      ON results (driverId);
CREATE INDEX idx_results_constructor_id ON results (constructorId);
CREATE INDEX idx_results_status_id      ON results (statusId);
CREATE INDEX idx_races_year             ON races (year);
CREATE INDEX idx_races_circuit_id       ON races (circuitId);
