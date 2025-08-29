# sim_utils.R
# Utilities for sampling covariates, regions, MPAs, and building splits.

suppressPackageStartupMessages({
  library(tidyverse); library(glue); library(jsonlite); library(yaml)
})

load_cfg <- function(path = "analysis/config.yml") yaml::read_yaml(path)

make_site_frame <- function(cfg){
  set.seed(cfg$seed)
  tibble(
    site_id = sprintf("S%03d", 1:cfg$n_sites),
    mpa_id  = sprintf("MPA%02d", rep(1:cfg$n_mpas, each = cfg$sites_per_mpa)[1:cfg$n_sites]),
    region  = sample(cfg$regions, cfg$n_sites, replace = TRUE),
    depth_m = pmax(2, rnorm(cfg$n_sites, cfg$depth_m$mean, cfg$depth_m$sd)),
    exposure = sample(cfg$exposure, cfg$n_sites, replace = TRUE),
    distance_to_market_km = pmax(5, rnorm(cfg$n_sites, cfg$distance_to_market_km_mean, cfg$distance_to_market_km_sd)),
    tourism_index    = pmin(1, pmax(0, rnorm(cfg$n_sites, cfg$tourism_index_mean, cfg$tourism_index_sd))),
    enforcement_index= pmin(1, pmax(0, rnorm(cfg$n_sites, cfg$enforcement_index_mean, cfg$enforcement_index_sd))),
    years_since_protection = pmax(0, rnorm(cfg$n_sites, cfg$years_since_protection_mean, cfg$years_since_protection_sd))
  )
}

time_frame <- function(cfg){
  tibble(time_id = 1:cfg$n_times)
}

site_time_grid <- function(sites, times){
  tidyr::crossing(sites, times) |>
    mutate(st_id = glue("{site_id}_T{time_id}"))
}

make_splits <- function(df, cfg){
  set.seed(cfg$seed + 10)
  groups <- if(cfg$split$strategy == "group_by_mpa") df$mpa_id else df$site_id
  uniq <- unique(groups)
  n <- length(uniq)
  val_n <- max(1, floor(cfg$split$val_frac * n))
  test_n <- max(1, floor(cfg$split$test_frac * n))
  val_ids <- sample(uniq, val_n)
  remaining <- setdiff(uniq, val_ids)
  test_ids <- sample(remaining, test_n)
  part <- if(cfg$split$strategy == "group_by_mpa") "mpa_id" else "site_id"
  df |>
    mutate(split = case_when(
      (!!sym(part)) %in% val_ids ~ "val",
      (!!sym(part)) %in% test_ids ~ "test",
      TRUE ~ "train"
    ))
}
