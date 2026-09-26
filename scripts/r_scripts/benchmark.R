library(tidyverse)
library(ggplot2)

benchmark_data <- read.csv("runtime_matrix.csv", header=TRUE, ",")

summary_table <- benchmark_data %>%
  group_by(target_depth) %>%
  summarise(
    Mean_Total_Time_Min = round(mean(total_time_sec) / 60, 2),
    Mean_Assembly_Time_Sec = round(mean(assembly_time_sec), 1),
    Success_Rate = paste0(round(mean(assembly_success) * 100, 1), "%"),
    Sample_Count = n()
  )    
    
print(summary_table)   


lod_plot <- ggplot(benchmark_data, aes(x = target_depth, y = assembly_success)) +
  geom_point(position = position_jitter(width = 1000, height = 0.02), 
             color = "#00bfa5", alpha = 0.7, size = 3) +
  geom_smooth(method = "glm", method.args = list(family = "binomial"), 
              color = "#00796b", fill = "#b2dfdb", alpha = 0.4) +
  scale_x_continuous(labels = scales::comma_format(), name = "Sequencing Depth (Reads)") +
  scale_y_continuous(labels = scales::percent_format(), name = "Assembly Success Rate", limits = c(-0.05, 1.05)) +
  theme_minimal(base_size = 14) +
  labs(
    title = "Limit of Detection (LoD) Inflection Curve",
    subtitle = "Assembly success probability across sub-sampled depth tiers"
  ) +
  theme(plot.title = element_text(face = "bold"))





##=================================================================================================##
#....Runtime Metrics...#
##=================================================================================================##

runtime_long <- benchmark_data %>%
  select(sample_id, target_depth, qc_time_sec, depletion_time_sec, assembly_time_sec) %>%
  pivot_longer(
    cols = c(qc_time_sec, depletion_time_sec, assembly_time_sec),
    names_to = "Stage",
    values_to = "Duration_Sec"
  ) %>%
  mutate(
    Duration_Min = Duration_Sec / 60,
    # Format depth tier as an ordered factor with comma formatting built-in
    Depth_Factor = factor(
      scales::comma(target_depth), 
      levels = scales::comma(sort(unique(target_depth)))
    ),
    # Clean up stage labels for plot legend
    Stage = case_when(
      Stage == "qc_time_sec" ~ "Quality Control (chopper)",
      Stage == "depletion_time_sec" ~ "Host Depletion (minimap2)",
      Stage == "assembly_time_sec" ~ "Pathogen Assembly (raven)"
    ),
    Stage = factor(Stage, levels = c("Quality Control (chopper)", "Host Depletion (minimap2)", "Pathogen Assembly (raven)"))
  )

# Calculate stage means per depth tier
stage_summary <- runtime_long %>%
  group_by(Depth_Factor, Stage) %>%
  summarise(Mean_Duration_Min = mean(Duration_Min), .groups = "drop")

# Calculate total mean runtime per depth tier for top labels
totals_summary <- stage_summary %>%
  group_by(Depth_Factor) %>%
  summarise(Total_Min = sum(Mean_Duration_Min), .groups = "drop")

# -------------------------------------------------------------------------
# STEP 2: Build the Stacked Bar Plot (Fixes Applied)
# -------------------------------------------------------------------------
runtime_plot <- ggplot(stage_summary, aes(x = Depth_Factor, y = Mean_Duration_Min, fill = Stage)) +
  # Replaced 'size' with 'linewidth' to resolve ggplot2 warning
  geom_col(width = 0.6, color = "#333333", linewidth = 0.3) +
  # Add total time text annotations above each bar
  geom_text(
    data = totals_summary,
    aes(x = Depth_Factor, y = Total_Min + (Total_Min * 0.05), 
        label = paste0(round(Total_Min, 1), " min"), fill = NULL),
    fontface = "bold", size = 4
  ) +
  scale_fill_manual(values = c("#80deea", "#26a69a", "#004d40")) +
  labs(
    title = "Computational Runtime Breakdown by Pipeline Stage",
    subtitle = "Mean execution time across sub-sampled depth tiers",
    x = "Sequencing Depth (Reads)",
    y = "Mean Wall-Clock Time (Minutes)",
    fill = "Pipeline Stage"
  ) +
  theme_minimal(base_size = 14) +
  theme(
    plot.title = element_text(face = "bold", size = 16),
    legend.position = "bottom",
    legend.title = element_blank(),
    panel.grid.major.x = element_blank()
  )

# -------------------------------------------------------------------------
# STEP 3: Save High-Resolution Figure
# -------------------------------------------------------------------------
output_path <- "./manuscript_figures/fig_runtime_breakdown.png"
ggsave(output_path, plot = runtime_plot, dpi = 300, width = 9, height = 8)
ggsave(output_path, plot = lod_plot, dpi = 300, width = 15, height = 8)    


























# =========================================================================
# Limit of Detection (LoD) Inflection Curve for PredKlebAMR
# =========================================================================

library(ggplot2)
library(dplyr)
library(scales)

# Load your actual data (Ensure df is loaded in your environment)
df <- read.csv("runtime_matrix.csv", header = TRUE)

# --- Step 1: Generate the Limit of Detection Inflection Curve ---
lod_plot <- ggplot(df, aes(x = target_depth, y = assembly_success)) +
  
  # A. Add Logistic Regression Curve (Binomial GLM)
  # This fixes the wild confidence interval expansion at low depths
  stat_smooth(
    method = "glm", 
    method.args = list(family = "binomial"),
    color = "#008B8B", 
    fill = "#008B8B", 
    alpha = 0.15,
    size = 1.2
  ) +
  
  # B. Overlay raw sample outcomes (0 or 1) with slight jitter
  geom_jitter(
    aes(y = assembly_success),
    color = "#008B8B",
    alpha = 0.6,
    width = 3000,   # Slight horizontal jitter across depth tiers
    height = 0.02   # Minimal vertical jitter to keep 0 and 1 distinct
  ) +
  
  # C. Format Axes using scales package
  scale_x_continuous(
    labels = comma,
    limits = c(0, max(df$target_depth, na.rm = TRUE) * 1.05)
  ) +
  scale_y_continuous(
    labels = percent_format(accuracy = 1),
    limits = c(-0.05, 1.05),
    breaks = c(0, 0.25, 0.50, 0.75, 1.00)
  ) +
  
  # D. Publication Styling
  theme_minimal(base_size = 14) +
  theme(
    panel.grid.minor = element_blank(),
    plot.title = element_text(face = "bold", size = 16),
    plot.subtitle = element_text(color = "gray30", size = 12),
    axis.title = element_text(face = "bold")
  ) +
  labs(
    title = "Limit of Detection (LoD) Inflection Curve",
    subtitle = "Assembly success probability across sub-sampled depth tiers",
    x = "Sequencing Depth (Reads)",
    y = "Assembly Success Rate"
  )

print(lod_plot)  


















# =========================================================================
# Limit of Detection (LoD) Inflection Curve with Threshold Annotations
# =========================================================================

library(ggplot2)
library(dplyr)
library(scales)


# =========================================================================
# Limit of Detection (LoD100) Inflection Curve for PredKlebAMR
# =========================================================================

library(ggplot2)
library(dplyr)
library(scales)

# --- Step 1: Fit the Binomial Logistic Regression Model ---
lod_model <- glm(assembly_success ~ target_depth, family = binomial(link = "logit"), data = df)

# --- Step 2: Calculate Exact Depth for ~100% Assembly Success (LoD100) ---
# We use p = 0.999 to represent 100% convergence mathematically
target_prob <- 0.999
logit_val <- log(target_prob / (1 - target_prob))

intercept <- coef(lod_model)[1]
slope <- coef(lod_model)[2]

# Solve for target_depth: (logit - intercept) / slope
lod_100_depth <- (logit_val - intercept) / slope
lod_100_rounded <- round(lod_100_depth)

cat("Calculated Depth required for ~100% Assembly Success (LoD100):", lod_100_rounded, "reads\n")

# --- Step 3: Create the Annotated ggplot2 Chart ---
lod_plot <- ggplot(df, aes(x = target_depth, y = assembly_success)) +
  
  # A. Binomial GLM Logistic Curve & Confidence Ribbon
  stat_smooth(
    method = "glm", 
    method.args = list(family = "binomial"),
    color = "#008B8B", 
    fill = "#008B8B", 
    alpha = 0.15,
    size = 1.2
  ) +
  
  # B. Individual Sample Data Points
  geom_jitter(
    aes(y = assembly_success),
    color = "#008B8B",
    alpha = 0.6,
    width = 3000,
    height = 0.02
  ) +
  
  # C. LoD100 Threshold Lines
  geom_vline(xintercept = lod_100_depth, linetype = "dashed", color = "firebrick", size = 0.8) +
  geom_hline(yintercept = 1.00, linetype = "dotted", color = "firebrick", size = 0.8) +
  
  # D. Text Annotation for LoD100
  annotate(
    "text", 
    x = lod_100_depth + 18000, 
    y = 0.50, 
    label = paste0("LoD100 Threshold:\n~", comma(lod_100_rounded), " reads"),
    color = "firebrick", 
    fontface = "bold", 
    size = 4.5,
    hjust = 0
  ) +
  
  # E. Axis Formatting
  scale_x_continuous(
    labels = comma,
    limits = c(0, max(df$target_depth, na.rm = TRUE) * 1.05)
  ) +
  scale_y_continuous(
    labels = percent_format(accuracy = 1),
    limits = c(-0.05, 1.05),
    breaks = c(0, 0.25, 0.50, 0.75, 1.00)
  ) +
  
  # F. Clean Publication Theme
  theme_minimal(base_size = 14) +
  theme(
    panel.grid.minor = element_blank(),
    plot.title = element_text(face = "bold", size = 16),
    plot.subtitle = element_text(color = "gray30", size = 12),
    axis.title = element_text(face = "bold")
  ) +
  labs(
    title = "Limit of Detection (LoD100) Inflection Curve",
    subtitle = "Assembly success probability across sub-sampled depth tiers",
    x = "Sequencing Depth (Reads)",
    y = "Assembly Success Rate"
  )

# --- Step 4: Render and Save Figure ---
print(lod_plot)

# Save high-resolution PNG for publication
ggsave(
  filename = "lod100_inflection_curve.png",
  plot = lod_plot,
  width = 8,
  height = 5,
  dpi = 300
)   


























