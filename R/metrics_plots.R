# metrics_plots.R
# Metrics computation and visualization functions for model comparison

suppressPackageStartupMessages({ 
  library(tidyverse)
  library(yardstick)
  library(ggplot2)
  library(patchwork)
})

#' Compute regression metrics for model predictions
#'
#' @param pred_long Long format predictions with columns: st_id, target, split, model, pred
#' @param truth_df Truth data frame with target variables
#' @return Data frame with metrics by target/split/model
compute_metrics <- function(pred_long, truth_df) {
  df <- pred_long %>%
    inner_join(truth_df, by = "st_id")

  # Compute metrics grouped by target, split, and model
  mets <- df %>%
    group_by(target, split, model) %>%
    summarise(
      n = n(),
      rmse = yardstick::rmse_vec(get(target[1]), pred),
      mae  = yardstick::mae_vec(get(target[1]), pred),
      rsq  = yardstick::rsq_vec(get(target[1]), pred),
      rho  = suppressWarnings(cor(get(target[1]), pred, method = "spearman", use = "complete.obs")),
      .groups = "drop"
    )
  
  mets
}

#' Plot RLM vs UVC correlation - main figure showing method comparison
#'
#' @param pred_long Long format predictions
#' @param truth_df Truth data frame
#' @param outpath Output file path
#' @return Output file path
plot_rlm_uvc_correlation <- function(pred_long, truth_df, 
                                   outpath = "figs/figure_rlm_uvc_correlation.png") {
  # Get RLM and best tabular model predictions for comparison
  df <- pred_long %>%
    filter(split == "test") %>%  # Focus on test set
    inner_join(truth_df, by = "st_id") %>%
    select(st_id, target, model, pred) %>%
    pivot_wider(names_from = model, values_from = pred) %>%
    # Assume we have RLM and at least one tabular model
    filter(!is.na(RLM))
  
  # Find best tabular model (lowest RMSE on validation)
  best_tabular <- pred_long %>%
    filter(split == "val", model != "RLM") %>%
    inner_join(truth_df, by = "st_id") %>%
    group_by(target, model) %>%
    summarise(rmse = sqrt(mean((pred - get(target[1]))^2)), .groups = "drop") %>%
    group_by(target) %>%
    slice_min(rmse, n = 1) %>%
    pull(model)
  
  # Create correlation plot for each target
  plots <- map(unique(df$target), function(tgt) {
    tgt_data <- df %>% filter(target == tgt)
    best_model <- best_tabular[which(unique(df$target) == tgt)]
    
    if (length(best_model) == 0 || !best_model %in% names(tgt_data)) {
      # Fallback to any available tabular model
      tabular_cols <- setdiff(names(tgt_data), c("st_id", "target", "RLM"))
      if (length(tabular_cols) > 0) {
        best_model <- tabular_cols[1]
      } else {
        return(NULL)
      }
    }
    
    # Calculate correlation
    cor_val <- cor(tgt_data$RLM, tgt_data[[best_model]], use = "complete.obs")
    
    ggplot(tgt_data, aes(x = .data[[best_model]], y = RLM)) +
      geom_point(alpha = 0.6, size = 2, color = "#2E86AB") +
      geom_smooth(method = "lm", se = TRUE, color = "#A23B72", alpha = 0.3) +
      geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "gray50") +
      labs(
        x = paste("UVC Tabular Prediction (", best_model, ")", sep = ""),
        y = "RLM Text-based Prediction",
        title = paste(str_to_title(gsub("_", " ", tgt)), 
                     "\nCorrelation: r =", round(cor_val, 3))
      ) +
      theme_bw() +
      theme(
        plot.title = element_text(hjust = 0.5, size = 12),
        axis.title = element_text(size = 11),
        panel.grid.minor = element_blank()
      ) +
      coord_fixed()
  })
  
  # Remove NULL plots and combine
  plots <- plots[!sapply(plots, is.null)]
  
  if (length(plots) > 0) {
    combined_plot <- wrap_plots(plots, ncol = 2)
    ggsave(outpath, combined_plot, width = 12, height = 8, dpi = 300)
  }
  
  outpath
}

#' Create parity plots for all models
#'
#' @param pred_long Long format predictions
#' @param truth_df Truth data frame
#' @param target Target variable to plot
#' @param outpath Output file path
#' @return Output file path
plot_parity <- function(pred_long, truth_df, target = "biomass_total", 
                       outpath = "figs/figure_parity_biomass_all.png") {
  df <- pred_long %>% 
    filter(target == !!target) %>% 
    inner_join(truth_df, by = "st_id")
  
  p <- ggplot(df, aes(x = pred, y = .data[[target]], color = model)) +
    geom_point(alpha = 0.6) +
    geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "gray50") +
    facet_grid(target ~ split, labeller = labeller(
      target = function(x) str_to_title(gsub("_", " ", x))
    )) +
    labs(x = "Predicted", y = "Observed", color = "Model") +
    theme_bw() +
    coord_fixed() +
    theme(
      legend.position = "none",
      plot.title = element_text(hjust = 0.5)
    ) +
    labs(title = paste("Parity Plots:", str_to_title(gsub("_", " ", target))))
  
  ggsave(outpath, p, width = 12, height = 8, dpi = 300)
  outpath
}

#' Plot residual distributions
#'
#' @param pred_long Long format predictions
#' @param truth_df Truth data frame
#' @param target Target variable to plot
#' @param outpath Output file path
#' @return Output file path
plot_residuals <- function(pred_long, truth_df, target = "biomass_total", 
                          outpath = "figs/figure_residuals_biomass_all.png") {
  df <- pred_long %>% 
    filter(target == !!target) %>% 
    inner_join(truth_df, by = "st_id") %>%
    mutate(resid = pred - .data[[target]])
  
  p <- ggplot(df, aes(x = resid, fill = model)) + 
    geom_histogram(bins = 30, alpha = 0.7) +
    facet_grid(split ~ model, scales = "free_y") +
    labs(
      x = paste("Residuals for", gsub("_", " ", target)),
      y = "Count",
      title = paste("Residual Distributions:", str_to_title(gsub("_", " ", target)))
    ) +
    theme_bw() +
    theme(
      legend.position = "none",
      plot.title = element_text(hjust = 0.5)
    ) +
    geom_vline(xintercept = 0, linetype = "dashed", alpha = 0.5)
  
  ggsave(outpath, p, width = 12, height = 8, dpi = 300)
  outpath
}

#' Plot calibration curves for coral cover predictions
#'
#' @param pred_long Long format predictions
#' @param truth_df Truth data frame
#' @param outpath Output file path
#' @return Output file path
plot_coral_calibration <- function(pred_long, truth_df, 
                                  outpath = "figs/figure_calibration_coral.png") {
  target <- "coral_cover"
  df <- pred_long %>% 
    filter(target == !!target) %>% 
    inner_join(truth_df, by = "st_id")
  
  # Create prediction bins using quantiles
  df <- df %>% 
    group_by(model, split) %>%
    mutate(
      bin = cut(pred, 
                breaks = quantile(pred, probs = seq(0, 1, 0.1), na.rm = TRUE), 
                include.lowest = TRUE)
    ) %>%
    ungroup()
  
  # Calculate calibration statistics
  cal <- df %>% 
    group_by(model, split, bin) %>%
    summarise(
      pred_mean = mean(pred, na.rm = TRUE), 
      obs_mean = mean(.data[[target]], na.rm = TRUE),
      n = n(),
      .groups = "drop"
    ) %>%
    filter(n >= 3)  # Only include bins with sufficient data
  
  p <- ggplot(cal, aes(x = pred_mean, y = obs_mean, color = model)) +
    geom_point(size = 2) + 
    geom_line(alpha = 0.7) + 
    geom_abline(intercept = 0, slope = 1, linetype = "dashed", color = "black") +
    facet_wrap(~ split) +
    labs(
      x = "Mean predicted coral cover (bin)",
      y = "Mean observed coral cover",
      color = "Model",
      title = "Calibration Curves: Coral Cover Predictions"
    ) +
    theme_bw() +
    theme(
      plot.title = element_text(hjust = 0.5),
      legend.position = "bottom"
    ) +
    coord_equal()
  
  ggsave(outpath, p, width = 10, height = 6, dpi = 300)
  outpath
}
