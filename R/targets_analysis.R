# targets_analysis.R
# Targets pipeline for comprehensive model analysis and benchmarking

suppressPackageStartupMessages({
  library(targets)
  library(tarchetypes)
  library(tidyverse)
})

source("R/features.R")
source("R/models_tabular.R")
source("R/metrics_plots.R")

# Analysis targets pipeline
tar_analysis <- list(
  # Feature engineering from UVC data
  tar_target(uvc_feats_all, build_uvc_features(uvc_tab, split_df)),

  # Split features for training and validation/test
  tar_target(uvc_feats_train, uvc_feats_all %>% filter(split == "train")),
  tar_target(uvc_feats_valtest, uvc_feats_all %>% filter(split %in% c("val", "test"))),

  # Fit and predict with all tabular models for each target
  tar_target(tabular_preds_long, {
    targets <- c("biomass_total", "biomass_apex", "biomass_herb", "coral_cover", "pred_herb_ratio")
    purrr::map(targets, ~fit_predict_all_tabular(uvc_feats_train, uvc_feats_valtest, targets_df, .x)) %>%
      list_rbind()
  }),

  # Placeholder for RLM predictions (training in progress)
  tar_target(rlm_preds_long, {
    # Return empty tibble while RLM training completes
    tibble(st_id = character(), split = character(), target = character(), 
           pred = numeric(), model = character())
  }),

  # Combine all predictions (tabular + RLM)
  tar_target(predictions_long, {
    bind_rows(tabular_preds_long, rlm_preds_long)
  }),

  # Save predictions for manuscript use
  tar_target(save_predictions_csv, {
    dir.create("analysis", showWarnings = FALSE)
    fp <- "analysis/predictions_long.csv"
    readr::write_csv(predictions_long, fp)
    fp
  }, format = "file"),

  # Compute comprehensive metrics
  tar_target(metrics_df, compute_metrics(predictions_long, targets_df)),

  # Save metrics for manuscript use
  tar_target(save_metrics_csv, {
    dir.create("analysis", showWarnings = FALSE)
    fp <- "analysis/metrics_model_comparison.csv"
    readr::write_csv(metrics_df, fp)
    fp
  }, format = "file"),

  # Generate comparison figures
  tar_target(fig_correlation, 
    plot_rlm_uvc_correlation(predictions_long, targets_df, "figs/figure_rlm_uvc_correlation.png"), 
    format = "file"),
  
  tar_target(fig_parity, 
    plot_parity(predictions_long, targets_df, "biomass_total", "figs/figure_parity_biomass_all.png"), 
    format = "file"),
  
  tar_target(fig_resid, 
    plot_residuals(predictions_long, targets_df, "biomass_total", "figs/figure_residuals_biomass_all.png"), 
    format = "file"),
  
  tar_target(fig_coral_cal, 
    plot_coral_calibration(predictions_long, targets_df, "figs/figure_calibration_coral.png"), 
    format = "file")
)
