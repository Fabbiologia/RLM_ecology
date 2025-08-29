# uvc_generator.R
# Simulates UVC-style counts and derived features with imperfect detection.

suppressPackageStartupMessages({ library(tidyverse) })

rnb <- function(mu, k) rnbinom(n = length(mu), mu = mu, size = k)

simulate_uvc <- function(truth, cfg){

  # Visibility categories per st_id
  set.seed(cfg$seed + 3)
  vis_levels <- names(cfg$detect_visibility_effects)
  vis_df <- truth |>
    distinct(st_id) |>
    mutate(visibility = sample(vis_levels, n(), replace = TRUE))

  df <- truth |>
    left_join(vis_df, by = "st_id") |>
    mutate(
      vis_effect = case_when(
        visibility == "poor" ~ cfg$detect_visibility_effects$poor,
        visibility == "ok" ~ cfg$detect_visibility_effects$ok,
        visibility == "good" ~ cfg$detect_visibility_effects$good,
        visibility == "excellent" ~ cfg$detect_visibility_effects$excellent,
        TRUE ~ 1.0
      ),
      detect_apex = pmin(0.99,
        cfg$detect_base * vis_effect *
        pmax(0.2, 1 + cfg$detect_depth_effect * (depth_m - 10))
      ),
      detect_meso = detect_apex * 0.9,
      detect_herb = detect_apex * 1.05
    ) |>
    mutate(
      mu_apex = apex_biomass/10 * detect_apex,
      mu_meso = meso_biomass/10 * detect_meso,
      mu_herb = herb_biomass/10 * detect_herb
    ) |>
    mutate(
      count_apex = rnb(pmax(0.5, mu_apex), cfg$count_overdisp_k),
      count_meso = rnb(pmax(0.5, mu_meso), cfg$count_overdisp_k),
      count_herb = rnb(pmax(0.5, mu_herb), cfg$count_overdisp_k),
      mean_size_cm = pmax(5, rnorm(n(), 25 + 0.1*apex_biomass - 0.05*herb_biomass, 25 * cfg$size_error_cv))
    )

  df |>
    transmute(
      site_id, mpa_id, region, time_id, st_id,
      depth_m, exposure, distance_to_market_km,
      tourism_index, enforcement_index, years_since_protection,
      visibility,
      count_apex, count_meso, count_herb, mean_size_cm
    )
}
