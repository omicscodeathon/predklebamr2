# summarize_full_resources.R: Analyze Full-Scale Metagenome Resource Usage

library(readr)
library(dplyr)

df <- read_csv("full_sample_resource_matrix.csv", show_col_types = FALSE)

# Generate Stage-Level Summary
stage_summary <- df %>%
  group_by(stage) %>%
  summarise(
    `Mean Time (min)` = round(mean(elapsed_sec, na.rm = TRUE) / 60, 2),
    `Peak RAM (GB)`   = round(max(max_ram_mb, na.rm = TRUE) / 1024, 2),
    `Mean RAM (GB)`   = round(mean(max_ram_mb, na.rm = TRUE) / 1024, 2),
    `Mean CPU (%)`    = round(mean(cpu_percent, na.rm = TRUE), 1),
    `Sample Count`    = n()
  )

# Calculate Total Pipeline Averages per Metagenome
total_summary <- df %>%
  group_by(sample_id) %>%
  summarise(
    Total_Time_Min = sum(elapsed_sec) / 60,
    Max_RAM_GB = max(max_ram_mb) / 1024
  ) %>%
  summarise(
    `Overall Mean Time per Metagenome (min)` = round(mean(Total_Time_Min), 2),
    `Overall Peak RAM across Pipeline (GB)`  = round(max(Max_RAM_GB), 2)
  )

cat("\n==========================================================\n")
cat("📊 STAGE-BY-STAGE RESOURCE USAGE (FULL 5-10GB METAGENOMES)\n")
cat("==========================================================\n")
print(stage_summary)

cat("\n==========================================================\n")
cat("📊 OVERALL PIPELINE SUMMARY PER SAMPLE\n")
cat("==========================================================\n")
print(total_summary)   







# summarize_contamination.R: Report Metagenome Host Contamination Statistics

contam_df <- read_csv("host_contamination_summary.csv", show_col_types = FALSE)

# Generate Summary Table
contam_summary <- contam_df %>%
  summarise(
    `Total Samples`            = n(),
    `Mean Host Contamination`  = paste0(round(mean(host_contamination_pct), 2), "%"),
    `Min Host Contamination`   = paste0(round(min(host_contamination_pct), 2), "%"),
    `Max Host Contamination`   = paste0(round(max(host_contamination_pct), 2), "%")
  )

cat("\n==========================================================\n")
cat("📊 HUMAN HOST CONTAMINATION SUMMARY ACROSS METAGENOMES\n")
cat("==========================================================\n")
print(contam_df)

cat("\n----------------------------------------------------------\n")
print(contam_summary)
cat("==========================================================\n")