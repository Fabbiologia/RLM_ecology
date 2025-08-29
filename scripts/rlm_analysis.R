# RLM Analysis Script
# Compute metrics and generate parity plots for RLM predictions

library(tidyverse)
library(here)

# Load predictions
preds <- readr::read_csv(here("models/rlm_main/rlm_predictions.csv"), show_col_types = FALSE)
cat("Loaded", nrow(preds), "predictions\n")

# Compute metrics for biomass variables that have predictions
target_cols <- c("biomass_total", "biomass_apex", "biomass_herb")
metrics <- map_dfr(target_cols, function(target) {
  pred_col <- paste0("pred_", target)
  
  preds %>%
    filter(!is.na(!!sym(target)), !is.na(!!sym(pred_col))) %>%
    group_by(split) %>%
    summarise(
      target = target,
      n = n(),
      rmse = sqrt(mean((!!sym(pred_col) - !!sym(target))^2, na.rm = TRUE)),
      mae = mean(abs(!!sym(pred_col) - !!sym(target)), na.rm = TRUE),
      r2 = {
        ss_res <- sum((!!sym(pred_col) - !!sym(target))^2, na.rm = TRUE)
        ss_tot <- sum((!!sym(target) - mean(!!sym(target), na.rm = TRUE))^2, na.rm = TRUE)
        1 - ss_res / ss_tot
      },
      rho = suppressWarnings(cor(!!sym(pred_col), !!sym(target), method = "spearman", use = "complete.obs")),
      .groups = "drop"
    )
})

cat("\nRLM Metrics:\n")
print(metrics)

# Create output directory
dir.create(here("figs"), showWarnings = FALSE)

# Generate parity plots
for (target in target_cols) {
  pred_col <- paste0("pred_", target)
  
  if (pred_col %in% colnames(preds)) {
    plot_data <- preds %>%
      filter(split %in% c("val", "test"), 
             !is.na(!!sym(target)), 
             !is.na(!!sym(pred_col)))
    
    if (nrow(plot_data) > 0) {
      p <- ggplot(plot_data, aes(x = !!sym(target), y = !!sym(pred_col), color = split)) +
        geom_point(alpha = 0.6, size = 1.5) +
        geom_abline(intercept = 0, slope = 1, linetype = "dashed", color = "black") +
        labs(
          x = paste("Observed", gsub("_", " ", target)),
          y = paste("Predicted", gsub("_", " ", target), "(RLM)"),
          color = "Split",
          title = paste("RLM Parity Plot:", str_to_title(gsub("_", " ", target)))
        ) +
        theme_bw() +
        theme(
          plot.title = element_text(hjust = 0.5),
          legend.position = "bottom"
        ) +
        coord_equal()
      
      output_path <- here("figs", paste0("rlm_parity_", target, ".png"))
      ggsave(output_path, plot = p, width = 6, height = 5, dpi = 300)
      cat("Saved parity plot:", output_path, "\n")
    }
  }
}

cat("\nRLM analysis completed!\n")
