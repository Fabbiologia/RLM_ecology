# process_model.R
# Generates latent ecological state z_{site,time} with autoregression and shocks.

suppressPackageStartupMessages({ library(tidyverse); library(zoo) })

simulate_latent_state <- function(grid, cfg){
  set.seed(cfg$seed + 1)

  # Baselines per site (random intercepts)
  site_eff <- grid |>
    distinct(site_id) |>
    mutate(
      apex_base = pmax(1, rnorm(n(), cfg$biomass$apex_mean, cfg$biomass$apex_sd)),
      meso_base = pmax(1, rnorm(n(), cfg$biomass$meso_mean, cfg$biomass$meso_sd)),
      herb_base = pmax(1, rnorm(n(), cfg$biomass$herb_mean, cfg$biomass$herb_sd)),
      coral_base = pmin(0.95, pmax(0.02, rnorm(n(), cfg$coral_cover$mean, cfg$coral_cover$sd))),
      macro_base = pmin(0.95, pmax(0.00, rnorm(n(), cfg$macroalgae_cover$mean, cfg$macroalgae_cover$sd))),
      rugosity_base = pmax(0.2, rnorm(n(), cfg$rugosity$mean, cfg$rugosity$sd))
    )

  # Initialize with baseline values for time 1
  df <- grid |>
    left_join(site_eff, by = "site_id") |>
    arrange(site_id, time_id) |>
    group_by(site_id) |>
    mutate(
      # Initialize all variables for time 1, then apply AR for subsequent times
      apex_biomass = ifelse(time_id == 1, apex_base, NA_real_),
      meso_biomass = ifelse(time_id == 1, meso_base, NA_real_),
      herb_biomass = ifelse(time_id == 1, herb_base, NA_real_),
      coral_cover = ifelse(time_id == 1, coral_base, NA_real_),
      macroalgae_cover = ifelse(time_id == 1, macro_base, NA_real_),
      rugosity = rugosity_base + rnorm(n(), 0, 0.08)
    )
  
  # Apply autoregression for subsequent time points
  for(t in 2:cfg$n_times) {
    df <- df |>
      group_by(site_id) |>
      mutate(
        apex_biomass = ifelse(time_id == t,
          pmax(0.1, lag(apex_biomass) * cfg$ar_phi +
               (enforcement_index - 0.5) * 30 - (tourism_index - 0.5) * 20 +
               rnorm(n(), 0, 10)),
          apex_biomass),
        meso_biomass = ifelse(time_id == t,
          pmax(0.1, lag(meso_biomass) * cfg$ar_phi +
               (enforcement_index - 0.5) * 20 - (tourism_index - 0.5) * 15 +
               rnorm(n(), 0, 20)),
          meso_biomass),
        herb_biomass = ifelse(time_id == t,
          pmax(0.1, lag(herb_biomass) * cfg$ar_phi +
               (1 - macro_base) * 40 + rnorm(n(), 0, 25)),
          herb_biomass),
        coral_cover = ifelse(time_id == t,
          pmin(0.95, pmax(0.01, lag(coral_cover) * cfg$ar_phi +
                          (enforcement_index - 0.5) * 0.05 - (tourism_index - 0.5) * 0.04 +
                          rnorm(n(), 0, 0.03))),
          coral_cover),
        macroalgae_cover = ifelse(time_id == t,
          pmin(0.95, pmax(0.00, lag(macroalgae_cover) * cfg$ar_phi +
                          (0.5 - coral_base) * 0.05 + rnorm(n(), 0, 0.03))),
          macroalgae_cover)
      ) |>
      ungroup()
  }
  
  df <- df |> ungroup()

  # Bleaching shocks
  set.seed(cfg$seed + 2)
  shock_idx <- runif(nrow(df)) < cfg$bleaching_prob
  df$coral_cover[shock_idx] <- pmax(
    0.01,
    df$coral_cover[shock_idx] - pmax(0, rnorm(sum(shock_idx), cfg$bleaching_impact_mean, cfg$bleaching_impact_sd))
  )

  df |>
    mutate(
      total_biomass = apex_biomass + meso_biomass + herb_biomass,
      pred_herb_ratio = apex_biomass / pmax(1, herb_biomass)
    )
}
