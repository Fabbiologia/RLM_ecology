# targets_synth.R
suppressPackageStartupMessages({ library(targets); library(tarchetypes); library(tidyverse); library(jsonlite); library(here) })
source("R/sim_utils.R")
source("R/process_model.R")
source("R/uvc_generator.R")
source("R/text_renderer.R")

tar_synth_pipeline <- list(
  tar_target(cfg, load_cfg("analysis/config.yml")),
  tar_target(sites, make_site_frame(cfg)),
  tar_target(times, time_frame(cfg)),
  tar_target(grid, site_time_grid(sites, times)),
  tar_target(truth, simulate_latent_state(grid, cfg)),

  # UVC and Text logs from same truth
  tar_target(uvc_tab, simulate_uvc(truth, cfg)),
  tar_target(text_logs, render_text_logs(truth, uvc_tab, cfg)),

  # Targets of interest for modeling
  tar_target(targets_df, truth |>
               transmute(st_id, site_id, mpa_id, time_id,
                         biomass_total = total_biomass,
                         biomass_apex = apex_biomass,
                         biomass_herb = herb_biomass,
                         coral_cover = coral_cover,
                         pred_herb_ratio = pred_herb_ratio)),

  # Splits (group-safe)
  tar_target(joined_for_split, targets_df |>
               left_join(uvc_tab, by = c("st_id","site_id","mpa_id","time_id")) |>
               left_join(text_logs, by = c("st_id","site_id","mpa_id","time_id"))),
  tar_target(split_df, make_splits(joined_for_split, cfg)),

  # Persist processed artifacts
  tar_target(save_truth, {
      fp <- here::here("data/processed/truth.csv"); dir.create(dirname(fp), showWarnings = FALSE, recursive = TRUE)
      readr::write_csv(targets_df, fp); fp
    }, format = "file"),

  tar_target(save_uvc, {
      fp <- here::here("data/processed/uvc.csv"); dir.create(dirname(fp), showWarnings = FALSE, recursive = TRUE)
      readr::write_csv(uvc_tab, fp); fp
    }, format = "file"),

  tar_target(save_text_jsonl, {
      fp <- here::here("data/processed/text_logs.jsonl"); dir.create(dirname(fp), showWarnings = FALSE, recursive = TRUE)
      con <- file(fp, open = "w", encoding = "UTF-8")
      apply(text_logs, 1, function(r) writeLines(jsonlite::toJSON(as.list(r), auto_unbox = TRUE), con))
      close(con); fp
    }, format = "file"),

  tar_target(save_split, {
      fp <- here::here("data/processed/split_assignments.csv"); dir.create(dirname(fp), showWarnings = FALSE, recursive = TRUE)
      readr::write_csv(split_df |> select(st_id, site_id, mpa_id, split), fp); fp
    }, format = "file"),

  # Quick QA summaries (tables) – figures come in next prompt
  tar_target(qc_summary, split_df |>
               group_by(split) |>
               summarise(n = n_distinct(st_id), sites = n_distinct(site_id), mpas = n_distinct(mpa_id))),

  tar_target(qc_biomass_range, targets_df |>
               summarise(across(starts_with("biomass"), list(min = min, max = max), .names = "{.col}_{.fn}")))
)
