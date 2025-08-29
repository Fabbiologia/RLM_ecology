# text_renderer.R
# Renders qualitative, noisy text logs from latent truths without leaking exact counts.

suppressPackageStartupMessages({ library(tidyverse); library(glue); library(jsonlite) })

draw_quantifier <- function(value, qmap){
  # value ~ expected count; map to fuzzy bins then sample a term
  labs <- names(qmap)
  bounds <- do.call(rbind, qmap) |> as_tibble(.name_repair = "unique")
  colnames(bounds) <- c("lo","hi")
  bins <- tibble(term = labs, lo = bounds$lo, hi = bounds$hi)
  cand <- bins |> filter(value >= lo, value <= hi)
  if(nrow(cand) == 0) return(sample(labs, 1))
  sample(cand$term, 1)
}

noisy_hint <- function(true_val, allow, jitter){
  if(!allow) return(NA_character_)
  jittered <- true_val * (1 + runif(1, -jitter, jitter))
  # Convert to rough bin (avoid precision)
  rng <- c(5, 10, 20, 30, 50, 80, 120, 200, 300, 500)
  nearest <- rng[which.min(abs(rng - jittered))]
  glue("~{nearest}")
}

render_log_pair <- function(row, cfg){
  # Expected counts (rough scale) from biomass proxies
  exp_apex <- row$apex_biomass/10
  exp_meso <- row$meso_biomass/10
  exp_herb <- row$herb_biomass/10

  q_apex <- draw_quantifier(exp_apex, cfg$quantifiers)
  q_meso <- draw_quantifier(exp_meso, cfg$quantifiers)
  q_herb <- draw_quantifier(exp_herb, cfg$quantifiers)

  persona <- sample(cfg$observer_personas, 1)[[1]]
  lang <- sample(names(cfg$language_mix), 1, prob = unlist(cfg$language_mix))

  # biases
  mult_abund <- 1 + persona$bias$abundance
  mult_size  <- 1 + persona$bias$size

  size_phrase_en <- c("mostly small","mixed sizes","several large","many large individuals")
  size_phrase_es <- c("principalmente pequeños","tamaños mixtos","varios grandes","muchos individuos grandes")

  size_pick <- function(){
    idx <- sample(1:4, 1)
    if(lang == "en") size_phrase_en[idx] else size_phrase_es[idx]
  }

  num_hint_apex <- noisy_hint(exp_apex, cfg$allow_numeric_hints, cfg$numeric_hint_jitter)
  num_hint_meso <- noisy_hint(exp_meso, cfg$allow_numeric_hints, cfg$numeric_hint_jitter)
  num_hint_herb <- noisy_hint(exp_herb, cfg$allow_numeric_hints, cfg$numeric_hint_jitter)

  # Sentences (drop some to simulate missingness)
  s <- list()
  if(lang == "en"){
    s <- c(
      glue("Site {row$site_id}, time {row$time_id}. Visibility {row$visibility}. Depth near {round(row$depth_m)} m."),
      glue("Apex predators: {q_apex} ({ifelse(is.na(num_hint_apex),'',num_hint_apex)})."),
      glue("Mesopredators: {q_meso} ({ifelse(is.na(num_hint_meso),'',num_hint_meso)})."),
      glue("Herbivores: {q_herb} ({ifelse(is.na(num_hint_herb),'',num_hint_herb)}), {size_pick()}."),
      if(row$coral_cover < 0.2) "Coral cover seems low with turf/macroalgae patches." else "Coral cover appears moderate to high.",
      if(runif(1) < 0.25) "Fishing gear or boats not observed." else "No clear signs of fishing."
    )
  } else {
    s <- c(
      glue("Sitio {row$site_id}, tiempo {row$time_id}. Visibilidad {row$visibility}. Profundidad ~{round(row$depth_m)} m."),
      glue("Depredadores tope: {q_apex} ({ifelse(is.na(num_hint_apex),'',num_hint_apex)})."),
      glue("Mesodepredadores: {q_meso} ({ifelse(is.na(num_hint_meso),'',num_hint_meso)})."),
      glue("Herbívoros: {q_herb} ({ifelse(is.na(num_hint_herb),'',num_hint_herb)}), {size_pick()}."),
      if(row$coral_cover < 0.2) "Cobertura coralina baja con parches de macroalgas." else "Cobertura coralina media a alta.",
      if(runif(1) < 0.25) "No se observaron artes de pesca ni botes." else "Sin señales claras de pesca."
    )
  }

  keep <- runif(length(s)) > cfg$drop_sentence_prob * (1 - persona$verbosity)
  s <- s[keep]
  text <- paste(s, collapse = " ")

  list(
    st_id = row$st_id, site_id = row$site_id, mpa_id = row$mpa_id, time_id = row$time_id,
    language = lang, persona = persona$id, text = text
  )
}

render_text_logs <- function(truth, uvc, cfg){
  # Join visibility/depth etc. from UVC table to avoid recompute
  base <- truth |>
    select(st_id, site_id, mpa_id, time_id, depth_m, coral_cover,
           apex_biomass, meso_biomass, herb_biomass) |>
    left_join(uvc |> select(st_id, visibility), by = "st_id")

  logs <- purrr::pmap_dfr(base, function(st_id, site_id, mpa_id, time_id, depth_m, coral_cover,
                                        apex_biomass, meso_biomass, herb_biomass, visibility){
    row <- tibble(st_id, site_id, mpa_id, time_id, depth_m, coral_cover,
                  apex_biomass, meso_biomass, herb_biomass, visibility)
    result <- render_log_pair(row, cfg)
    tibble(
      st_id = result$st_id,
      site_id = result$site_id,
      mpa_id = result$mpa_id,
      time_id = result$time_id,
      language = result$language,
      persona = result$persona,
      text = result$text
    )
  })
  
  logs
}
