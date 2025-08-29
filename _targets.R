library(targets)
library(tarchetypes)
tar_option_set(packages = c("tidyverse","jsonlite","here","yaml","readr","reticulate","ggplot2","patchwork","yardstick","glmnet","ranger","xgboost","broom"))

source("R/targets_synth.R")
source("R/rlm_interface.R")
source("R/targets_analysis.R")

# RLM pipeline targets
tar_rlm <- list(
  tar_target(rlm_trained, {
    rlm_train()
    "models/rlm_main"
  }, format = "file", cue = tar_cue(mode = "always")),
  
  tar_target(rlm_preds_df, rlm_predict()),
  
  tar_target(rlm_metrics, {
    target_cols <- c("biomass_total", "biomass_apex", "biomass_herb", "coral_cover", "pred_herb_ratio")
    compute_rlm_metrics(rlm_preds_df, target_cols)
  }),
  
  tar_target(fig_rlm_parity_biomass, {
    create_parity_plot(rlm_preds_df, "biomass_total", "figs/rlm_parity_biomass.png")
  }, format = "file"),
  
  tar_target(fig_rlm_parity_coral, {
    create_parity_plot(rlm_preds_df, "coral_cover", "figs/rlm_parity_coral.png")
  }, format = "file"),
  
  tar_target(fig_rlm_parity_apex, {
    create_parity_plot(rlm_preds_df, "biomass_apex", "figs/rlm_parity_apex.png")
  }, format = "file")
)

# Combine pipelines: synthetic data → tabular models → analysis (skip RLM for now)
list(
  tar_synth_pipeline,
  tar_analysis
) |> unlist(recursive = FALSE)
