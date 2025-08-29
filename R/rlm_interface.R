# rlm_interface.R
# R interface for Regression Language Model (RLM) training and prediction

suppressPackageStartupMessages({
  library(reticulate)
  library(tidyverse)
  library(here)
})

.use_venv <- function() {
  # Activate project Python virtual environment if present
  venv_path <- here(".venv")
  if (dir.exists(venv_path)) {
    reticulate::use_virtualenv(venv_path, required = TRUE)
  } else {
    warning("Python virtual environment not found at .venv - using system Python")
  }
}

#' Train RLM model on synthetic reef ecology text logs
#'
#' @param text_jsonl Path to text logs JSONL file
#' @param truth_csv Path to truth CSV file  
#' @param split_csv Path to split assignments CSV file
#' @param outdir Output directory for trained model
#' @param seed Random seed for reproducibility
#' @return Path to trained model directory
rlm_train <- function(text_jsonl = "data/processed/text_logs.jsonl",
                      truth_csv = "data/processed/truth.csv", 
                      split_csv = "data/processed/split_assignments.csv",
                      outdir = "models/rlm_main", 
                      seed = 123) {
  
  cat("Setting up Python environment for RLM training...\n")
  .use_venv()
  
  # Import Python module
  py_train <- reticulate::import("pyrlm.train_rlm", convert = TRUE)
  
  # Create argument object that mimics argparse.Namespace
  args <- reticulate::py_eval("type('Args', (), {})()")
  args$text_jsonl <- text_jsonl
  args$truth_csv <- truth_csv
  args$split_csv <- split_csv
  args$outdir <- outdir
  args$seed <- as.integer(seed)
  
  cat("Starting RLM training...\n")
  cat("  Input files:\n")
  cat("    Text logs:", text_jsonl, "\n")
  cat("    Truth data:", truth_csv, "\n") 
  cat("    Split assignments:", split_csv, "\n")
  cat("  Output directory:", outdir, "\n")
  
  # Run training
  py_train$main(args)
  
  cat("RLM training completed!\n")
  invisible(outdir)
}

#' Generate RLM predictions on validation and test sets
#'
#' @param model_dir Path to trained model directory
#' @param text_jsonl Path to text logs JSONL file
#' @param truth_csv Path to truth CSV file
#' @param split_csv Path to split assignments CSV file  
#' @param outdir Output directory for predictions
#' @return Data frame with predictions
rlm_predict <- function(model_dir = "models/rlm_main",
                        text_jsonl = "data/processed/text_logs.jsonl",
                        truth_csv = "data/processed/truth.csv",
                        split_csv = "data/processed/split_assignments.csv", 
                        outdir = "models/rlm_main") {
  
  cat("Setting up Python environment for RLM prediction...\n")
  .use_venv()
  
  # Import Python module
  py_predict <- reticulate::import("pyrlm.predict_rlm", convert = TRUE)
  
  # Create argument object
  args <- reticulate::py_eval("type('Args', (), {})()")
  args$model_dir <- model_dir
  args$text_jsonl <- text_jsonl
  args$truth_csv <- truth_csv
  args$split_csv <- split_csv
  args$outdir <- outdir
  
  cat("Generating RLM predictions...\n")
  cat("  Model directory:", model_dir, "\n")
  cat("  Output directory:", outdir, "\n")
  
  # Run prediction
  py_predict$main(args)
  
  # Load and return predictions
  pred_path <- file.path(outdir, "rlm_predictions.csv")
  if (file.exists(pred_path)) {
    predictions <- readr::read_csv(pred_path, show_col_types = FALSE)
    cat("Loaded", nrow(predictions), "predictions\n")
    return(predictions)
  } else {
    stop("Prediction file not found: ", pred_path)
  }
}

#' Compute regression metrics for RLM predictions
#'
#' @param pred_df Data frame with predictions and truth values
#' @param target_cols Vector of target column names
#' @return Data frame with metrics by target and split
compute_rlm_metrics <- function(pred_df, target_cols = c("biomass_total", "biomass_apex", "biomass_herb", "coral_cover", "pred_herb_ratio")) {
  
  metrics_list <- purrr::map_dfr(target_cols, function(target) {
    pred_col <- paste0("pred_", target)
    
    if (!pred_col %in% colnames(pred_df)) {
      return(tibble(target = target, split = character(), n = 0, rmse = NA, mae = NA, r2 = NA, rho = NA))
    }
    
    pred_df %>%
      filter(!is.na(.data[[target]]), !is.na(.data[[pred_col]])) %>%
      group_by(split) %>%
      summarise(
        target = target,
        n = n(),
        rmse = sqrt(mean((.data[[pred_col]] - .data[[target]])^2, na.rm = TRUE)),
        mae = mean(abs(.data[[pred_col]] - .data[[target]]), na.rm = TRUE),
        r2 = {
          ss_res <- sum((.data[[pred_col]] - .data[[target]])^2, na.rm = TRUE)
          ss_tot <- sum((.data[[target]] - mean(.data[[target]], na.rm = TRUE))^2, na.rm = TRUE)
          1 - ss_res / ss_tot
        },
        rho = suppressWarnings(cor(.data[[pred_col]], .data[[target]], method = "spearman", use = "complete.obs")),
        .groups = "drop"
      )
  })
  
  return(metrics_list)
}

#' Create parity plots for RLM predictions
#'
#' @param pred_df Data frame with predictions and truth values
#' @param target_col Target column to plot
#' @param output_path Output path for plot
#' @return Path to saved plot
create_parity_plot <- function(pred_df, target_col = "biomass_total", output_path = "figs/rlm_parity_plot.png") {
  
  pred_col <- paste0("pred_", target_col)
  
  if (!pred_col %in% colnames(pred_df)) {
    stop("Prediction column not found: ", pred_col)
  }
  
  # Create output directory
  dir.create(dirname(output_path), showWarnings = FALSE, recursive = TRUE)
  
  # Filter to validation and test sets with valid predictions
  plot_data <- pred_df %>%
    filter(split %in% c("val", "test"), 
           !is.na(.data[[target_col]]), 
           !is.na(.data[[pred_col]]))
  
  if (nrow(plot_data) == 0) {
    warning("No valid data for parity plot")
    return(NULL)
  }
  
  # Create plot
  p <- ggplot(plot_data, aes(x = .data[[target_col]], y = .data[[pred_col]], color = split)) +
    geom_point(alpha = 0.6, size = 1.5) +
    geom_abline(intercept = 0, slope = 1, linetype = "dashed", color = "black") +
    labs(
      x = paste("Observed", gsub("_", " ", target_col)),
      y = paste("Predicted", gsub("_", " ", target_col), "(RLM)"),
      color = "Split",
      title = paste("RLM Parity Plot:", gsub("_", " ", str_to_title(target_col)))
    ) +
    theme_bw() +
    theme(
      plot.title = element_text(hjust = 0.5),
      legend.position = "bottom"
    ) +
    coord_equal()
  
  # Save plot
  ggsave(output_path, plot = p, width = 6, height = 5, dpi = 300)
  cat("Parity plot saved to:", output_path, "\n")
  
  return(output_path)
}
