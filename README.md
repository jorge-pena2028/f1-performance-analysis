# Formula 1 Performance Analysis (2018-2024)

A data analysis project using **R** and **SQL** that investigates the relationship between qualifying performance, race outcomes, driver consistency, and constructor competitiveness across seven seasons of Formula 1 racing using real historical data.

## Project Overview

This project demonstrates a complete analytical workflow in both **R** and **SQL**: loading multi-table relational data from the Ergast database, auditing and cleaning it, merging into a unified dataset via JOINs, engineering meaningful features, computing correlations and window-based statistics, and producing statistical summaries and visualizations.

### Key Questions

- How strongly does starting grid position predict race finishing position?
- Does this relationship vary across seasons or regulatory eras?
- Which drivers are the most consistent performers?
- How has constructor competitiveness shifted over time?

## Data Source

The dataset comes from the [Formula 1 World Championship (1950-2024)](https://www.kaggle.com/datasets/rohanrao/formula-1-world-championship-1950-2020) Kaggle dataset, contributed by **Vopani (Rohan Rao)**. The underlying data is sourced from the **Ergast Developer API**, a comprehensive historical database of Formula 1 results, standings, and statistics. This analysis focuses on the 2018-2024 seasons.

| File | Description | Records |
|------|-------------|---------|
| `drivers.csv` | Driver biographical information (name, nationality, DOB, code) | 864 drivers |
| `races.csv` | Race calendar, circuits, and session schedule | 1,125 races |
| `constructors.csv` | Constructor/team information | 212 constructors |
| `results.csv` | Race results at the driver-race level (grid, position, points, status) | ~26,700 results |
| `status.csv` | Lookup table mapping status codes to descriptions | 141 statuses |
| `circuits.csv` | Circuit details (name, location, country, coordinates) | 77 circuits |

## SQL Analysis

A core component of this project is a fully relational **SQL** layer that mirrors and extends the R analysis. The SQL scripts are compatible with **MySQL 8+** and **PostgreSQL 12+** and demonstrate proficiency in relational database design, complex querying, and analytical SQL.

### Relational Schema Design

The database schema (`sql/create_tables.sql`) defines six normalized tables -- `drivers`, `races`, `constructors`, `results`, `status`, and `circuits` -- linked by primary and foreign key relationships:

- **`results.driverId`** references **`drivers.driverId`**
- **`results.raceId`** references **`races.raceId`**
- **`results.constructorId`** references **`constructors.constructorId`**
- **`results.statusId`** references **`status.statusId`**
- **`races.circuitId`** references **`circuits.circuitId`**

Constraints enforce referential integrity, and indexes on foreign key columns and frequently filtered fields optimize query performance.

### Analytical Queries

The analysis file (`sql/analysis_queries.sql`) contains ten queries that showcase a range of SQL techniques:

| Technique | How It Is Used |
|-----------|----------------|
| **Multi-table JOINs** | A unified view joins six tables to produce a single driver-race-level analytical dataset, combining driver demographics, race metadata, circuit details, constructor information, and status descriptions |
| **Window functions** | `ROW_NUMBER()`, `AVG() OVER (PARTITION BY ... ORDER BY ... ROWS BETWEEN)` compute running averages, per-driver rolling performance, and season rankings without collapsing rows |
| **Era-based analysis** | A `CASE` expression classifies seasons into regulatory eras (2018-2021 hybrid V6, 2022-2024 ground-effect), enabling grouped comparisons of grid-to-finish correlation across rule sets |
| **Correlation computation** | Pearson correlation between grid and finish position is calculated in pure SQL using the statistical formula, broken down by season and by era |
| **Feature engineering** | Derived columns such as `position_gain`, `podium` flag, `points_finish` indicator, and `dnf` flag are computed inline |
| **Aggregation and grouping** | Constructor performance is tracked per season (total points, average finish, podium counts), and drivers are ranked by finishing-position variance to measure consistency |
| **Grid bucket analysis** | Starting positions are grouped into buckets (Front Row, Top 5, Midfield, etc.) with aggregate statistics per bucket |

### SQL Files

| File | Description |
|------|-------------|
| `sql/create_tables.sql` | DDL: table definitions with primary keys, foreign keys, constraints, and indexes |
| `sql/load_data.sql` | `LOAD DATA` (MySQL) and `COPY` (PostgreSQL) statements to import CSV files |
| `sql/analysis_queries.sql` | Ten analytical queries covering JOINs, window functions, correlation, era comparison, and feature engineering |

To use the SQL component, run the scripts in order: `create_tables.sql`, then `load_data.sql` (after adjusting file paths), then any query from `analysis_queries.sql`.

## Methodology

1. **Data Auditing** -- Check dimensions, column types, and missing value patterns across all tables.
2. **Cleaning and Merging** -- Rename columns for clarity, join status descriptions and circuit names, impute missing values, then merge all tables into a single driver-race level analytical dataset.
3. **Feature Engineering** -- Derive `position_gain` (grid minus finish), `podium` indicator, `points_finish` indicator, `dnf` flag, and `era` classification.
4. **Exploratory Data Analysis** -- Compute summary statistics, Pearson correlations between grid and finish position (overall, by season, and by era).
5. **Driver Consistency** -- Quantify consistency using the variance of finishing positions; rank drivers by this metric.
6. **Constructor Longitudinal Analysis** -- Track total points, average finish position, and podium counts per constructor per season.
7. **Visualization** -- Generate five publication-quality plots summarizing the findings.

## Key Findings

- **Grid position is a strong predictor of race outcome**, with a high Pearson correlation between qualifying and finishing position across all seasons.
- **Front-row starters dominate podiums**, with pole sitters achieving podium finishes in the majority of races. Podium probability drops sharply beyond P4 on the grid.
- **Driver consistency varies significantly** -- elite drivers at top teams exhibit low finishing position variance, while midfield and backmarker drivers show higher variance.
- **Constructor competitiveness shifts with regulation changes** -- the 2022 ground-effect regulations reshuffled the competitive order, with Red Bull Racing gaining a dominant advantage.

## Visualizations

The analysis script generates five plots saved to the `output/` directory:

1. **Grid vs Finish Position** -- Scatter plot with linear regression and era coloring
2. **Driver Consistency** -- Bar chart of finishing position variance for top drivers
3. **Constructor Performance** -- Line plot of championship points across seasons
4. **Position Gain Distribution** -- Histogram showing the distribution of places gained/lost
5. **Podium Rate by Grid Position** -- Bar chart showing podium probability from each starting slot

## How to Run

### Prerequisites

- R (version 4.0 or later)
- Required packages: `dplyr`, `tidyr`, `readr`, `ggplot2`

### Instructions

```bash
cd f1-performance-analysis
Rscript analysis.R
```

The script will automatically install any missing packages. All visualizations are saved to the `output/` directory, and a summary of findings is printed to the console.

## Project Structure

```
f1-performance-analysis/
├── analysis.R           # Main R analysis script
├── drivers.csv          # Driver data (Ergast)
├── races.csv            # Race calendar data (Ergast)
├── constructors.csv     # Constructor data (Ergast)
├── results.csv          # Race results data (Ergast)
├── status.csv           # Status lookup table (Ergast)
├── circuits.csv         # Circuit details (Ergast)
├── sql/                 # SQL schema and analytical queries
│   ├── create_tables.sql
│   ├── load_data.sql
│   └── analysis_queries.sql
├── output/              # Generated visualizations (PNG)
├── .gitignore
└── README.md
```

## Acknowledgments

- **Data**: [Formula 1 World Championship (1950-2024)](https://www.kaggle.com/datasets/rohanrao/formula-1-world-championship-1950-2020) by Vopani (Rohan Rao) on Kaggle, sourced from the [Ergast Developer API](http://ergast.com/mrd/).
- The Ergast API was maintained by Chris Newell and provided freely accessible Formula 1 data from 1950 onward.
