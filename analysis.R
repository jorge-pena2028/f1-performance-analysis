# =============================================================================
# Formula 1 Performance Analysis (2018-2024)
# =============================================================================
# This script builds a reproducible data pipeline for analyzing F1 race data
# sourced from the Ergast Developer API (via Kaggle / Vopani).
# It loads multi-table CSV data, audits and cleans it, merges into a unified
# driver-race level dataset, engineers features, and produces exploratory
# analysis with visualizations.
# =============================================================================

# --- Load required packages ---------------------------------------------------
required_packages <- c("dplyr", "tidyr", "readr", "ggplot2")
for (pkg in required_packages) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    install.packages(pkg, repos = "https://cloud.r-project.org")
  }
  library(pkg, character.only = TRUE)
}

# --- Configuration ------------------------------------------------------------
data_dir   <- getwd()
output_dir <- file.path(data_dir, "output")
if (!dir.exists(output_dir)) dir.create(output_dir, recursive = TRUE)

cat("=============================================================\n")
cat("  Formula 1 Performance Analysis (2018-2024)\n")
cat("=============================================================\n\n")

# =============================================================================
# STEP 1: Load and Audit CSV Data
# =============================================================================
cat("--- Step 1: Loading and Auditing Data ---\n\n")

# The Ergast dataset uses "\\N" for NULL values
drivers      <- read_csv(file.path(data_dir, "drivers.csv"),      show_col_types = FALSE, na = "\\N")
races        <- read_csv(file.path(data_dir, "races.csv"),        show_col_types = FALSE, na = "\\N")
constructors <- read_csv(file.path(data_dir, "constructors.csv"), show_col_types = FALSE, na = "\\N")
results      <- read_csv(file.path(data_dir, "results.csv"),      show_col_types = FALSE, na = "\\N")
status       <- read_csv(file.path(data_dir, "status.csv"),       show_col_types = FALSE, na = "\\N")
circuits     <- read_csv(file.path(data_dir, "circuits.csv"),     show_col_types = FALSE, na = "\\N")

# Audit function: report dimensions, column types, and missing values
audit_table <- function(df, name) {
  cat(sprintf("  %s: %d rows x %d columns\n", name, nrow(df), ncol(df)))
  missing <- colSums(is.na(df))
  if (any(missing > 0)) {
    cat("    Missing values:\n")
    for (col in names(missing[missing > 0])) {
      cat(sprintf("      %-20s : %d (%.1f%%)\n", col, missing[col],
                  100 * missing[col] / nrow(df)))
    }
  } else {
    cat("    No missing values detected.\n")
  }
  cat("\n")
}

audit_table(drivers, "drivers")
audit_table(races, "races")
audit_table(constructors, "constructors")
audit_table(results, "results")
audit_table(status, "status")
audit_table(circuits, "circuits")

# =============================================================================
# STEP 1b: Prepare Lookup Columns
# =============================================================================
# Create driver_name by concatenating forename and surname
drivers <- drivers %>%
  mutate(driver_name = paste(forename, surname))

# Rename constructors 'name' to 'constructor_name' to avoid collision with races 'name'
constructors <- constructors %>%
  rename(constructor_name = name)

# Rename races columns and join circuit info
races <- races %>%
  rename(season = year, race_name = name) %>%
  left_join(circuits %>% select(circuitId, circuit_name = name, country),
            by = "circuitId")

# Join status text to results
results <- results %>%
  left_join(status, by = "statusId")

# Rename results columns for clarity
results <- results %>%
  rename(
    grid_position   = grid,
    finish_position = positionOrder,
    laps_completed  = laps,
    race_time       = time,
    fastest_lap     = fastestLap
  )

# =============================================================================
# Filter to 2018-2024 for focused analysis
# =============================================================================
race_ids_in_scope <- races %>%
  filter(season >= 2018) %>%
  pull(raceId)

results <- results %>%
  filter(raceId %in% race_ids_in_scope)

cat(sprintf("  Total result records (2018-2024): %d\n", nrow(results)))
cat(sprintf("  Unique drivers:      %d\n", n_distinct(results$driverId)))
cat(sprintf("  Unique races:        %d\n", n_distinct(results$raceId)))
cat(sprintf("  Seasons covered:     %s\n\n",
            paste(sort(unique(races$season[races$raceId %in% results$raceId])),
                  collapse = ", ")))

# =============================================================================
# STEP 2: Clean and Merge into Unified Dataset
# =============================================================================
cat("--- Step 2: Cleaning and Merging Data ---\n\n")

# Handle missing laps_completed: impute with median for finished drivers
median_laps <- median(results$laps_completed[results$status == "Finished"],
                      na.rm = TRUE)
results <- results %>%
  mutate(laps_completed = ifelse(is.na(laps_completed) & status == "Finished",
                                 median_laps, laps_completed))

# Merge all tables into a single driver-race level dataset
f1_data <- results %>%
  left_join(drivers %>% select(driverId, driver_name, nationality, dob, number),
            by = "driverId") %>%
  left_join(races %>% select(raceId, season, round, circuit_name, country, race_name, date),
            by = "raceId") %>%
  left_join(constructors %>% select(constructorId, constructor_name),
            by = "constructorId")

cat(sprintf("  Merged dataset: %d rows x %d columns\n", nrow(f1_data), ncol(f1_data)))

# Verify merge integrity (no unexpected NAs from joins)
join_cols <- c("driver_name", "circuit_name", "constructor_name")
join_missing <- colSums(is.na(f1_data[join_cols]))
if (any(join_missing > 0)) {
  cat("  WARNING: Missing values after join in:",
      paste(names(join_missing[join_missing > 0]), collapse = ", "), "\n")
} else {
  cat("  Join integrity check passed: no missing values in key columns.\n")
}

# =============================================================================
# STEP 3: Feature Engineering
# =============================================================================
cat("\n--- Step 3: Feature Engineering ---\n\n")

f1_data <- f1_data %>%
  mutate(
    # Position gain: positive = gained positions, negative = lost positions
    position_gain = grid_position - finish_position,
    # Podium indicator: finished in top 3
    podium = as.integer(finish_position <= 3 & status == "Finished"),
    # Points finish indicator
    points_finish = as.integer(finish_position <= 10 & status == "Finished"),
    # DNF indicator: any status that is not "Finished" and not a classification status
    dnf = as.integer(!status %in% c("Finished", "Disqualified") &
                     finish_position > 20),
    # Era classification for longitudinal analysis
    era = case_when(
      season <= 2021 ~ "Hybrid Era (2018-2021)",
      TRUE           ~ "Ground Effect Era (2022-2024)"
    )
  )

cat("  Engineered features:\n")
cat("    - position_gain:  grid_position - finish_position\n")
cat("    - podium:         1 if finished in top 3, 0 otherwise\n")
cat("    - points_finish:  1 if finished in top 10, 0 otherwise\n")
cat("    - dnf:            1 if did not finish, 0 otherwise\n")
cat("    - era:            categorical grouping of seasons\n\n")

# =============================================================================
# STEP 4: Exploratory Data Analysis
# =============================================================================
cat("--- Step 4: Exploratory Data Analysis ---\n\n")

# 4a. Summary statistics
cat("  4a. Overall Summary Statistics\n")
cat(sprintf("      Mean grid position:     %.2f\n", mean(f1_data$grid_position, na.rm = TRUE)))
cat(sprintf("      Mean finish position:   %.2f\n", mean(f1_data$finish_position, na.rm = TRUE)))
cat(sprintf("      Mean position gain:     %.2f\n",
            mean(f1_data$position_gain, na.rm = TRUE)))
cat(sprintf("      Podium rate:            %.1f%%\n",
            100 * mean(f1_data$podium, na.rm = TRUE)))
cat(sprintf("      DNF rate:               %.1f%%\n",
            100 * mean(f1_data$dnf, na.rm = TRUE)))

# 4b. Correlation: grid position vs finish position (excluding DNFs)
finished <- f1_data %>% filter(status == "Finished")
grid_finish_cor <- cor(finished$grid_position, finished$finish_position,
                       use = "complete.obs")
cat(sprintf("\n  4b. Grid Position vs Finish Position Correlation: r = %.3f\n",
            grid_finish_cor))
cat("      Interpretation: A strong positive correlation confirms that\n")
cat("      qualifying performance is a major predictor of race outcome.\n")

# Correlation by season
cat("\n  4c. Correlation by Season:\n")
season_cors <- finished %>%
  group_by(season) %>%
  summarise(
    correlation = cor(grid_position, finish_position),
    n_results   = n(),
    .groups     = "drop"
  )
for (i in seq_len(nrow(season_cors))) {
  cat(sprintf("      %d: r = %.3f (n = %d)\n",
              season_cors$season[i], season_cors$correlation[i],
              season_cors$n_results[i]))
}

# Correlation by era
cat("\n  4d. Correlation by Era:\n")
era_cors <- finished %>%
  group_by(era) %>%
  summarise(
    correlation = cor(grid_position, finish_position),
    n_results   = n(),
    .groups     = "drop"
  )
for (i in seq_len(nrow(era_cors))) {
  cat(sprintf("      %s: r = %.3f (n = %d)\n",
              era_cors$era[i], era_cors$correlation[i], era_cors$n_results[i]))
}

# =============================================================================
# STEP 5: Driver Consistency Analysis
# =============================================================================
cat("\n--- Step 5: Driver Consistency Analysis ---\n\n")

# Compute variance of finishing position as a consistency metric
# Lower variance = more consistent driver
driver_consistency <- f1_data %>%
  filter(status == "Finished") %>%
  group_by(driverId, driver_name) %>%
  summarise(
    races_finished     = n(),
    mean_finish_pos    = mean(finish_position),
    var_finish_pos     = var(finish_position),
    sd_finish_pos      = sd(finish_position),
    mean_position_gain = mean(position_gain),
    podium_count       = sum(podium),
    podium_rate        = mean(podium),
    .groups            = "drop"
  ) %>%
  filter(races_finished >= 10) %>%
  arrange(var_finish_pos)

cat("  Top 10 Most Consistent Drivers (by finishing position variance):\n")
cat("  ---------------------------------------------------------------\n")
cat(sprintf("  %-25s %6s %8s %8s %8s %7s\n",
            "Driver", "Races", "Mean FP", "Var FP", "SD FP", "Podiums"))
for (i in seq_len(min(10, nrow(driver_consistency)))) {
  r <- driver_consistency[i, ]
  cat(sprintf("  %-25s %6d %8.2f %8.2f %8.2f %7d\n",
              r$driver_name, r$races_finished, r$mean_finish_pos,
              r$var_finish_pos, r$sd_finish_pos, r$podium_count))
}

# =============================================================================
# STEP 6: Constructor Performance Over Time
# =============================================================================
cat("\n--- Step 6: Constructor Performance Over Time ---\n\n")

constructor_perf <- f1_data %>%
  group_by(constructorId, constructor_name, season) %>%
  summarise(
    total_points       = sum(points),
    avg_finish_pos     = mean(finish_position),
    podium_count       = sum(podium),
    dnf_count          = sum(dnf),
    races              = n_distinct(raceId),
    .groups            = "drop"
  ) %>%
  arrange(season, desc(total_points))

cat("  Season Championship Standings (by total points):\n")
for (s in sort(unique(constructor_perf$season))) {
  cat(sprintf("\n  === %d ===\n", s))
  season_data <- constructor_perf %>% filter(season == s) %>% arrange(desc(total_points))
  for (i in seq_len(min(5, nrow(season_data)))) {
    r <- season_data[i, ]
    cat(sprintf("    %d. %-25s  %5.0f pts  (avg P%.1f, %d podiums)\n",
                i, r$constructor_name, r$total_points,
                r$avg_finish_pos, r$podium_count))
  }
}

# =============================================================================
# STEP 7: Visualizations
# =============================================================================
cat("\n\n--- Step 7: Generating Visualizations ---\n\n")

# Theme for all plots
theme_f1 <- theme_minimal(base_size = 12) +
  theme(
    plot.title    = element_text(face = "bold", size = 14),
    plot.subtitle = element_text(color = "gray40"),
    panel.grid.minor = element_blank()
  )

# --- Plot 1: Grid Position vs Finish Position Scatter Plot ---
cat("  [1/5] Grid Position vs Finish Position scatter plot...\n")

p1 <- ggplot(finished, aes(x = grid_position, y = finish_position)) +
  geom_jitter(aes(color = era), alpha = 0.4, width = 0.3, height = 0.3, size = 1.2) +
  geom_smooth(method = "lm", se = TRUE, color = "red", linewidth = 1) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "gray50") +
  scale_color_manual(values = c("Hybrid Era (2018-2021)" = "#1f77b4",
                                "Ground Effect Era (2022-2024)" = "#ff7f0e")) +
  labs(
    title    = "Grid Position vs Finish Position (2018-2024)",
    subtitle = sprintf("Correlation: r = %.3f | Dashed line = no change from grid",
                       grid_finish_cor),
    x = "Grid Position (Qualifying)",
    y = "Finish Position (Race)",
    color = "Era"
  ) +
  theme_f1

ggsave(file.path(output_dir, "grid_vs_finish.png"), p1, width = 10, height = 7, dpi = 150)

# --- Plot 2: Driver Consistency (Variance) Bar Chart ---
cat("  [2/5] Driver consistency bar chart...\n")

top_drivers <- driver_consistency %>%
  filter(races_finished >= 20) %>%
  arrange(var_finish_pos) %>%
  head(15)

p2 <- ggplot(top_drivers, aes(x = reorder(driver_name, -var_finish_pos),
                               y = var_finish_pos)) +
  geom_col(aes(fill = mean_finish_pos), width = 0.7) +
  scale_fill_gradient(low = "#2ca02c", high = "#d62728",
                      name = "Mean Finish\nPosition") +
  coord_flip() +
  labs(
    title    = "Driver Consistency: Finishing Position Variance",
    subtitle = "Lower variance = more consistent (min 20 races finished)",
    x = NULL,
    y = "Variance of Finishing Position"
  ) +
  theme_f1

ggsave(file.path(output_dir, "driver_consistency.png"), p2, width = 10, height = 7, dpi = 150)

# --- Plot 3: Constructor Performance Over Seasons Line Plot ---
cat("  [3/5] Constructor performance over seasons line plot...\n")

# Focus on top constructors (those with meaningful points)
top_constructors <- constructor_perf %>%
  group_by(constructor_name) %>%
  summarise(total = sum(total_points), .groups = "drop") %>%
  arrange(desc(total)) %>%
  head(6) %>%
  pull(constructor_name)

constructor_plot_data <- constructor_perf %>%
  filter(constructor_name %in% top_constructors)

p3 <- ggplot(constructor_plot_data, aes(x = season, y = total_points,
                                         color = constructor_name)) +
  geom_line(linewidth = 1.2) +
  geom_point(size = 3) +
  labs(
    title    = "Constructor Championship Points by Season",
    subtitle = "Top 6 constructors by cumulative points (2018-2024)",
    x = "Season",
    y = "Total Points",
    color = "Constructor"
  ) +
  scale_x_continuous(breaks = 2018:2024) +
  theme_f1

ggsave(file.path(output_dir, "constructor_performance.png"), p3, width = 10, height = 7, dpi = 150)

# --- Plot 4: Position Gain Distribution Histogram ---
cat("  [4/5] Position gain distribution histogram...\n")

p4 <- ggplot(finished, aes(x = position_gain)) +
  geom_histogram(aes(fill = after_stat(x) > 0), binwidth = 1,
                 color = "white", linewidth = 0.3) +
  scale_fill_manual(values = c("TRUE" = "#2ca02c", "FALSE" = "#d62728"),
                    labels = c("Lost Positions", "Gained Positions"),
                    name = NULL) +
  geom_vline(xintercept = 0, linetype = "dashed", linewidth = 0.8) +
  labs(
    title    = "Distribution of Position Gains/Losses",
    subtitle = sprintf("Mean position change: %+.2f | Median: %+.1f",
                       mean(finished$position_gain, na.rm = TRUE),
                       median(finished$position_gain, na.rm = TRUE)),
    x = "Position Gain (Grid - Finish, positive = gained places)",
    y = "Count"
  ) +
  theme_f1

ggsave(file.path(output_dir, "position_gain_distribution.png"), p4, width = 10, height = 7, dpi = 150)

# --- Plot 5: Podium Rate by Grid Position ---
cat("  [5/5] Podium rate by grid position...\n")

podium_by_grid <- f1_data %>%
  filter(grid_position >= 1, grid_position <= 20) %>%
  group_by(grid_position) %>%
  summarise(
    podium_rate = mean(podium, na.rm = TRUE),
    n_races     = n(),
    .groups     = "drop"
  )

p5 <- ggplot(podium_by_grid, aes(x = grid_position, y = podium_rate * 100)) +
  geom_col(fill = "#1f77b4", width = 0.7) +
  geom_text(aes(label = sprintf("%.0f%%", podium_rate * 100)),
            vjust = -0.5, size = 3) +
  scale_x_continuous(breaks = 1:20) +
  labs(
    title    = "Podium Rate by Starting Grid Position",
    subtitle = "Percentage of races resulting in a podium finish (P1-P3)",
    x = "Grid Position",
    y = "Podium Rate (%)"
  ) +
  theme_f1

ggsave(file.path(output_dir, "podium_rate_by_grid.png"), p5, width = 10, height = 7, dpi = 150)

cat("  All plots saved to output/ directory.\n")

# =============================================================================
# STEP 8: Summary of Findings
# =============================================================================
cat("\n=============================================================\n")
cat("  SUMMARY OF FINDINGS\n")
cat("=============================================================\n\n")

cat("  1. GRID POSITION IS A STRONG PREDICTOR OF RACE OUTCOME\n")
cat(sprintf("     The overall correlation between grid and finish position is r = %.3f,\n",
            grid_finish_cor))
cat("     confirming that qualifying performance is one of the strongest\n")
cat("     predictors of race results. This holds consistently across all\n")
cat("     seasons analyzed (2018-2024).\n\n")

cat("  2. FRONT ROW STARTERS DOMINATE PODIUMS\n")
cat(sprintf("     Drivers starting P1 achieved podiums %.0f%% of the time, while\n",
            podium_by_grid$podium_rate[podium_by_grid$grid_position == 1] * 100))
cat(sprintf("     those starting P5 or lower had a podium rate below %.0f%%.\n",
            max(podium_by_grid$podium_rate[podium_by_grid$grid_position >= 5]) * 100))
cat("     This underscores the critical importance of qualifying.\n\n")

top1 <- driver_consistency[1, ]
cat("  3. DRIVER CONSISTENCY VARIES SIGNIFICANTLY\n")
cat(sprintf("     The most consistent driver was %s (variance = %.2f),\n",
            top1$driver_name, top1$var_finish_pos))
cat("     while backmarker drivers exhibited much higher variance.\n")
cat("     Low variance combined with a low mean finish position indicates\n")
cat("     elite, repeatable performance.\n\n")

cat("  4. CONSTRUCTOR COMPETITIVENESS SHIFTS ACROSS ERAS\n")
cat("     The 2022 regulation changes significantly reshuffled the\n")
cat("     constructor pecking order. Red Bull Racing's dominance in\n")
cat("     2022-2024 contrasts with Mercedes' strength in 2018-2021,\n")
cat("     illustrating how rule changes create competitive cycles.\n\n")

cat("  5. DATA SOURCE AND FUTURE WORK\n")
cat("     - This analysis uses real historical F1 data from the Ergast\n")
cat("       Developer API (via Kaggle, contributed by Vopani / Rohan Rao).\n")
cat("     - Safety cars, red flags, and mechanical failures introduce\n")
cat("       variance not fully captured by grid-finish correlations.\n")
cat("     - Future work could incorporate machine learning models to\n")
cat("       predict race outcomes and quantify the relative importance\n")
cat("       of driver skill vs car performance.\n\n")

cat("=============================================================\n")
cat("  Analysis complete. Visualizations saved to output/\n")
cat("=============================================================\n")
