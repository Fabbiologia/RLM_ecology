# features.R
# UVC feature engineering for tabular models

suppressPackageStartupMessages({ 
  library(tidyverse)
  library(janitor) 
})

#' Build engineered features from UVC data for tabular modeling
#'
#' @param uvc UVC tabular data with counts and covariates
#' @param split_df Data frame with st_id and split assignments
#' @return Data frame with engineered features suitable for ML models
build_uvc_features <- function(uvc, split_df) {
  df <- uvc %>%
    left_join(split_df %>% select(st_id, split), by = "st_id") %>%
    mutate(
      # Log-transformed counts (handle zeros)
      log1p_apex = log1p(count_apex),
      log1p_meso = log1p(count_meso), 
      log1p_herb = log1p(count_herb),
      
      # Total counts and proportions
      total_count = count_apex + count_meso + count_herb,
      prop_apex = if_else(total_count > 0, count_apex / total_count, 0),
      prop_meso = if_else(total_count > 0, count_meso / total_count, 0),
      prop_herb = if_else(total_count > 0, count_herb / total_count, 0),
      
      # Transformed continuous variables
      log1p_dist_market = log1p(distance_to_market_km),
      depth_m = pmax(depth_m, 0.1),  # Ensure positive depth
      years_since_protection = pmax(years_since_protection, 0),
      
      # Ensure categorical variables are factors
      across(c(exposure, visibility, region), as.factor)
    ) %>%
    clean_names()

  # Select relevant features for modeling (numeric only for now to avoid contrasts issues)
  df %>%
    select(
      # Identifiers and metadata
      st_id, site_id, mpa_id, split,
      
      # Engineered count features
      log1p_apex, log1p_meso, log1p_herb, total_count,
      prop_apex, prop_meso, prop_herb,
      
      # Size and environmental features
      mean_size_cm, depth_m, log1p_dist_market,
      
      # Management and socioeconomic features
      tourism_index, enforcement_index, years_since_protection
      
      # Note: Categorical features (exposure, visibility, region) temporarily excluded
      # to avoid contrasts issues in model matrix creation
    )
}
