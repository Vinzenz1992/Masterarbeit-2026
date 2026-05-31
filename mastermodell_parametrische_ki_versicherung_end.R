# MASTERMODELL PARAMETRISCHE KI-VERSICHERUNG - VERSION OHNE DASHBOARD-ZUSATZPAKET
# Ziel: realistischere Versicherer-Sicht ohne Änderung des Trigger-Kerns
# Modellname: mastermodell

# Schritt 1: Pakete laden und Ausgabeordner mit gleichem Namen vorbereiten ---

required_packages <- c(
  "tidyverse",
  "scales"
)

# CRAN-Quelle setzen, falls in RStudio noch kein Mirror ausgewählt wurde.
options(repos = c(CRAN = "https://cloud.r-project.org"))

missing_packages <- required_packages[!required_packages %in% installed.packages()[, "Package"]]
if (length(missing_packages) > 0) {
  install.packages(missing_packages, dependencies = TRUE)
}

library(tidyverse)
library(scales)


set.seed(26052026)

modell_name <- "mastermodell"

# Ausgabeordner: alle Tabellen und Grafiken werden in einen Ordner mit demselben Namen geschrieben.
# Der Ordner wird im aktuellen Arbeitsverzeichnis von RStudio erstellt.
output_folder_name <- "mastermodell_parametrische_ki_versicherung_zusatzgrafiken_rv_korrigiert"
output_dir <- file.path(getwd(), output_folder_name)
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

# Schritt 2: Modellparameter festlegen ---------------------------------------

model_settings <- list(
  modell_name = modell_name,
  n_participants = 5000,
  n_sim = 2000,
  n_years = 5,
  systemic_shock_prob = 0.06,
  technology_dependency_growth = 0.06,
  control_improvement = 0.025,
  quota_share = 0.20,
  stop_loss_attachment_share = 0.006,
  stop_loss_limit_share = 0.020,
  monitoring_cost_per_vn = 24,
  admin_expense_ratio = 0.12,
  safety_loading_ratio = 0.12,
  profit_loading_ratio = 0.06,
  capital_cost_rate = 0.08,
  reinsurance_loading_ratio = 0.25,
  participant_sample_per_year = 500
)

# Schritt 3: Fachliche Trigger-Schwellen je Ereignisart festlegen ------------
# Die Trigger werden nicht mehr pauschal über einen allgemeinen Schweregrad definiert.
# Jede Ereignisart erhält eigene, objektiv messbare Trigger-KPIs und Schwellenwerte.
# Diese Werte sind Modellannahmen und müssen in der Arbeit als indikative Schwellenwerte erläutert werden.

trigger_settings <- list(
  common = list(
    evidence_quality_threshold = 0.75,
    min_business_criticality = 3,
    planned_event_probability = 0.02
  ),
  model_service_outage = list(
    availability_24h_threshold = 0.98,
    cumulative_downtime_min_threshold = 120,
    payout_25_min = 120,
    payout_50_min = 240,
    payout_75_min = 480,
    payout_100_min = 1440
  ),
  integrity_security_event = list(
    integrity_violation_score_threshold = 0.70,
    validation_failure_increase_threshold = 0.15,
    payout_25_score = 0.70,
    payout_50_score = 0.80,
    payout_75_score = 0.90,
    payout_100_score = 0.95
  ),
  privacy_data_event = list(
    ai_link_score_threshold = 0.70,
    affected_records_threshold = 100,
    payout_25_records = 100,
    payout_50_records = 1000,
    payout_75_records = 10000,
    payout_100_records = 100000
  ),
  hallucination_output_error = list(
    tested_outputs_threshold = 500,
    critical_output_error_rate_threshold = 0.05,
    error_rate_vs_baseline_threshold = 1.00,
    payout_25_error_rate = 0.05,
    payout_50_error_rate = 0.08,
    payout_75_error_rate = 0.12,
    payout_100_error_rate = 0.20
  ),
  bias_discrimination_event = list(
    min_group_n_threshold = 100,
    bias_gap_pp_threshold = 0.10,
    p_value_threshold = 0.05,
    persistence_days_threshold = 7,
    affected_decisions_threshold = 1000,
    payout_25_bias_gap = 0.10,
    payout_50_bias_gap = 0.15,
    payout_75_bias_gap = 0.20,
    payout_100_bias_gap = 0.30
  ),
  model_performance_degradation = list(
    psi_threshold = 0.20,
    error_rate_increase_threshold = 0.10,
    persistence_hours_threshold = 6,
    tested_cases_threshold = 1000,
    payout_25_intensity = 0.35,
    payout_50_intensity = 0.50,
    payout_75_intensity = 0.65,
    payout_100_intensity = 0.80
  )
)

trigger_catalog <- tibble::tribble(
  ~event_type, ~event_label, ~trigger_kpi, ~threshold_text, ~payout_logic,
  "model_service_outage", "KI-Systemausfall", "Verfügbarkeit im 24h-Fenster UND kumulierte Nichtverfügbarkeit", "Availability < 98,0% UND Downtime >= 120 Minuten", "120-239 Min. = 25%, 240-479 Min. = 50%, 480-1.439 Min. = 75%, ab 1.440 Min. = 100%",
  "integrity_security_event", "Integritäts- und Security-Ereignis", "bestätigte Manipulation, Integritätsverletzungs-Score, Validierungsfehleranstieg", "Score >= 0,70 UND Validierungsfehleranstieg >= 15%", "Score 0,70-0,79 = 25%, 0,80-0,89 = 50%, 0,90-0,94 = 75%, ab 0,95 = 100%",
  "privacy_data_event", "Datenschutz- und Datenereignis", "bestätigtes Datenereignis, KI-Bezug, betroffene Datensätze oder sensible Daten", "AI-Link-Score >= 0,70 UND >= 100 Datensätze oder sensible Daten", "100-999 = 25%, 1.000-9.999 = 50%, 10.000-99.999 = 75%, ab 100.000 oder schwere sensible Exposition = 100%",
  "hallucination_output_error", "Objektiv messbarer Output-Fehler", "geprüfte Outputs, kritische Fehlerquote, Fehleranstieg gegenüber Baseline", ">= 500 Outputs UND kritische Fehlerquote >= 5% UND Fehleranstieg >= 100%", "5-7,99% = 25%, 8-11,99% = 50%, 12-19,99% = 75%, ab 20% = 100%",
  "bias_discrimination_event", "Objektiv messbare Bias-Abweichung", "Mindestfallzahl, Bias-Gap, Signifikanz, Persistenz oder betroffene Entscheidungen", "Gruppengröße >= 100 UND Bias-Gap >= 10 PP UND p <= 0,05 UND Persistenz >= 7 Tage oder >= 1.000 Entscheidungen", "10-14,99 PP = 25%, 15-19,99 PP = 50%, 20-29,99 PP = 75%, ab 30 PP = 100%",
  "model_performance_degradation", "Modell-Drift und Performance-Degradation", "PSI, relativer Fehlerratenanstieg, Persistenz, geprüfte Fälle", "PSI >= 0,20 UND Fehleranstieg >= 10% UND Persistenz >= 6h UND geprüfte Fälle >= 1.000", "Drift-Intensität 0,35-0,49 = 25%, 0,50-0,64 = 50%, 0,65-0,79 = 75%, ab 0,80 = 100%"
)

# Schritt 4: Hilfsfunktionen definieren --------------------------------------

calc_lognormal_params <- function(median_value, q90_value) {
  sdlog <- (log(q90_value) - log(median_value)) / qnorm(0.90)
  meanlog <- log(median_value)
  list(meanlog = meanlog, sdlog = sdlog)
}

calc_var <- function(x, p = 0.99) {
  as.numeric(quantile(x, probs = p, na.rm = TRUE, names = FALSE))
}

calc_tvar <- function(x, p = 0.99) {
  threshold <- calc_var(x, p)
  mean(x[x >= threshold], na.rm = TRUE)
}

payout_pct_from_severity <- function(severity) {
  dplyr::case_when(
    severity >= 0.80 ~ 1.00,
    severity >= 0.65 ~ 0.75,
    severity >= 0.50 ~ 0.50,
    severity >= 0.35 ~ 0.25,
    TRUE ~ 0.00
  )
}


safe_mean <- function(x) {
  if (all(is.na(x))) {
    NA_real_
  } else {
    mean(x, na.rm = TRUE)
  }
}

apply_reinsurance <- function(gross_payout, portfolio_limit, settings) {
  quota_recovery <- gross_payout * settings$quota_share
  retained_after_quota <- gross_payout - quota_recovery
  attachment <- portfolio_limit * settings$stop_loss_attachment_share
  stop_loss_limit <- portfolio_limit * settings$stop_loss_limit_share
  stop_loss_recovery <- pmin(pmax(retained_after_quota - attachment, 0), stop_loss_limit)
  net_payout <- retained_after_quota - stop_loss_recovery
  total_recovery <- quota_recovery + stop_loss_recovery
  tibble(
    gross_payout = gross_payout,
    quota_recovery = quota_recovery,
    stop_loss_recovery = stop_loss_recovery,
    total_reinsurance_recovery = total_recovery,
    net_payout_after_reinsurance = net_payout
  )
}

# Schritt 5: Versicherungsnehmer-Portfolio erstellen -------------------------

industry_table <- tibble::tribble(
  ~industry, ~industry_weight, ~industry_probability,
  "Finanzdienstleistung", 1.35, 0.13,
  "Gesundheit", 1.30, 0.10,
  "Industrie", 1.15, 0.18,
  "Handel", 1.00, 0.17,
  "IT- und Plattformgeschäft", 1.45, 0.12,
  "Öffentliche Dienstleistungen", 1.10, 0.08,
  "Beratung und Dienstleistung", 0.95, 0.14,
  "Sonstige", 0.85, 0.08
)

size_table <- tibble::tribble(
  ~size_class, ~size_weight, ~loss_size_multiplier, ~size_probability,
  "Klein", 0.80, 0.70, 0.42,
  "Mittel", 1.00, 1.00, 0.38,
  "Groß", 1.35, 1.65, 0.16,
  "Sehr groß", 1.75, 2.30, 0.04
)

provider_table <- tibble::tribble(
  ~provider, ~provider_weight, ~provider_probability,
  "Hyperscaler A", 1.25, 0.28,
  "Hyperscaler B", 1.20, 0.24,
  "Hyperscaler C", 1.15, 0.18,
  "KI-Spezialanbieter", 1.10, 0.16,
  "On-Premise / Open Source", 0.90, 0.14
)

portfolio <- tibble(participant_id = seq_len(model_settings$n_participants)) %>%
  mutate(
    industry = sample(
      industry_table$industry,
      size = n(),
      replace = TRUE,
      prob = industry_table$industry_probability
    ),
    size_class = sample(
      size_table$size_class,
      size = n(),
      replace = TRUE,
      prob = size_table$size_probability
    ),
    provider = sample(
      provider_table$provider,
      size = n(),
      replace = TRUE,
      prob = provider_table$provider_probability
    ),
    ai_criticality = sample(1:5, size = n(), replace = TRUE, prob = c(0.08, 0.18, 0.34, 0.27, 0.13)),
    monitoring_maturity = sample(1:5, size = n(), replace = TRUE, prob = c(0.07, 0.16, 0.34, 0.30, 0.13)),
    incident_response_maturity = sample(1:5, size = n(), replace = TRUE, prob = c(0.08, 0.20, 0.35, 0.25, 0.12)),
    data_quality_score = pmin(1, pmax(0.20, rbeta(n(), shape1 = 5, shape2 = 3))),
    governance_score = pmin(100, pmax(25, round(rnorm(n(), mean = 67, sd = 14))))
  ) %>%
  left_join(industry_table, by = "industry") %>%
  left_join(size_table, by = "size_class") %>%
  left_join(provider_table, by = "provider") %>%
  mutate(
    annual_limit = case_when(
      size_class == "Klein" ~ sample(seq(50000, 150000, by = 10000), n(), replace = TRUE),
      size_class == "Mittel" ~ sample(seq(150000, 350000, by = 25000), n(), replace = TRUE),
      size_class == "Groß" ~ sample(seq(350000, 750000, by = 50000), n(), replace = TRUE),
      TRUE ~ sample(seq(750000, 1500000, by = 100000), n(), replace = TRUE)
    ),
    risk_score_raw =
      28 * industry_weight +
      18 * size_weight +
      12 * provider_weight +
      8 * ai_criticality -
      4.5 * monitoring_maturity -
      3.5 * incident_response_maturity -
      18 * data_quality_score -
      0.10 * governance_score,
    underwriting_score = scales::rescale(risk_score_raw, to = c(15, 95)),
    underwriting_class = cut(
      underwriting_score,
      breaks = c(-Inf, 35, 50, 65, Inf),
      labels = c("niedrig", "moderat", "erhöht", "hoch"),
      right = TRUE
    ),
    risk_multiplier = exp((underwriting_score - mean(underwriting_score)) / 35),
    quality_credit = pmin(1.12, pmax(0.88, 1 - 0.10 * (data_quality_score - mean(data_quality_score)))),
    portfolio_limit_weight = annual_limit / sum(annual_limit)
  )

portfolio_limit <- sum(portfolio$annual_limit)

# Schritt 6: Ereignisarten und Triggerlogik festlegen ------------------------
# Der Trigger-Kern bleibt fachlich getrennt von Pricing, Underwriting und Rückversicherung.

event_params <- tibble::tribble(
  ~event_type, ~event_label, ~base_lambda, ~loss_median, ~loss_q90, ~sublimit_share, ~systemic_weight,
  "model_service_outage", "KI-Systemausfall", 0.115, 26000, 120000, 0.40, 0.45,
  "integrity_security_event", "Integritäts- und Security-Ereignis", 0.070, 46000, 190000, 0.45, 0.35,
  "privacy_data_event", "Datenschutz- und Datenereignis", 0.045, 62000, 260000, 0.35, 0.25,
  "hallucination_output_error", "Objektiv messbarer Output-Fehler", 0.090, 21000, 90000, 0.25, 0.15,
  "bias_discrimination_event", "Objektiv messbare Bias-Abweichung", 0.035, 31000, 125000, 0.20, 0.10,
  "model_performance_degradation", "Modell-Drift und Performance-Degradation", 0.105, 24000, 105000, 0.30, 0.30
)

# Schritt 7: Ein Simulationsjahr berechnen -----------------------------------

simulate_one_year <- function(sim_id, year_id, portfolio, event_params, settings, portfolio_limit) {
  n_vn <- nrow(portfolio)

  actual_loss_total <- numeric(n_vn)
  gross_payout_total <- numeric(n_vn)
  trigger_count_total <- integer(n_vn)

  systemic_occurs <- runif(1) < settings$systemic_shock_prob
  shock_provider <- if (systemic_occurs) {
    sample(provider_table$provider, size = 1, prob = provider_table$provider_probability)
  } else {
    NA_character_
  }
  shock_intensity <- if (systemic_occurs) rbeta(1, shape1 = 2.2, shape2 = 3.8) else 0

  event_rows <- vector("list", nrow(event_params))

  for (j in seq_len(nrow(event_params))) {
    event_j <- event_params[j, ]
    provider_hit <- systemic_occurs & portfolio$provider == shock_provider

    technology_trend <- 1 + settings$technology_dependency_growth * (year_id - 1)
    control_trend <- pmax(0.85, 1 - settings$control_improvement * (year_id - 1))

    lambda_vec <- event_j$base_lambda *
      portfolio$risk_multiplier *
      technology_trend *
      control_trend *
      ifelse(provider_hit, 1 + 3.0 * shock_intensity * event_j$systemic_weight, 1)

    incident_count <- rpois(n_vn, lambda = lambda_vec)
    event_occurs <- incident_count > 0

    severity <- pmin(
      1,
      pmax(
        0,
        rbeta(n_vn, shape1 = 2.0, shape2 = 4.5) +
          0.045 * (portfolio$ai_criticality - 3) +
          ifelse(provider_hit, shock_intensity * event_j$systemic_weight, 0)
      )
    )

    evidence_quality <- pmin(
      1,
      pmax(
        0,
        0.52 +
          0.26 * portfolio$data_quality_score +
          0.08 * portfolio$monitoring_maturity / 5 +
          0.08 * portfolio$governance_score / 100 +
          rnorm(n_vn, mean = 0, sd = 0.05)
      )
    )

    verification_probability <- pmin(
      0.99,
      0.68 +
        0.20 * portfolio$data_quality_score +
        0.06 * portfolio$monitoring_maturity / 5 +
        0.04 * portfolio$governance_score / 100
    )

    production_ai_service <- TRUE
    planned_event <- runif(n_vn) < trigger_settings$common$planned_event_probability
    business_criticality_ok <- portfolio$ai_criticality >= trigger_settings$common$min_business_criticality
    evidence_ok <- evidence_quality >= trigger_settings$common$evidence_quality_threshold

    common_trigger_ok <- event_occurs &
      production_ai_service &
      !planned_event &
      business_criticality_ok &
      evidence_ok

    # KPI-Vektoren werden für alle Ereignisarten vorbereitet.
    # Nicht relevante KPIs bleiben NA und werden nur in der Ergebnisdatei dokumentiert.
    availability_24h <- rep(NA_real_, n_vn)
    cumulative_downtime_min <- rep(NA_real_, n_vn)
    integrity_violation_score <- rep(NA_real_, n_vn)
    validation_failure_increase <- rep(NA_real_, n_vn)
    affected_records <- rep(NA_real_, n_vn)
    ai_link_score <- rep(NA_real_, n_vn)
    critical_output_error_rate <- rep(NA_real_, n_vn)
    error_rate_vs_baseline <- rep(NA_real_, n_vn)
    tested_outputs <- rep(NA_real_, n_vn)
    bias_gap_pp <- rep(NA_real_, n_vn)
    min_group_n <- rep(NA_real_, n_vn)
    bias_p_value <- rep(NA_real_, n_vn)
    persistence_days <- rep(NA_real_, n_vn)
    affected_decisions <- rep(NA_real_, n_vn)
    psi_score <- rep(NA_real_, n_vn)
    error_rate_increase <- rep(NA_real_, n_vn)
    persistence_hours <- rep(NA_real_, n_vn)
    tested_cases <- rep(NA_real_, n_vn)

    trigger_raw <- rep(FALSE, n_vn)
    trigger_metric <- rep(0, n_vn)
    trigger_logic_text <- NA_character_
    trigger_value_text <- NA_character_

    if (event_j$event_type == "model_service_outage") {
      ts <- trigger_settings$model_service_outage

      cumulative_downtime_min <- ifelse(
        event_occurs,
        pmax(
          0,
          rlnorm(n_vn, meanlog = log(95), sdlog = 0.80) *
            (0.80 + 0.18 * portfolio$ai_criticality) +
            ifelse(provider_hit, shock_intensity * 900, 0)
        ),
        0
      )
      availability_24h <- pmax(0, 1 - cumulative_downtime_min / 1440)

      outage_intensity <- dplyr::case_when(
        cumulative_downtime_min >= ts$payout_100_min ~ 0.80,
        cumulative_downtime_min >= ts$payout_75_min ~ 0.65,
        cumulative_downtime_min >= ts$payout_50_min ~ 0.50,
        cumulative_downtime_min >= ts$payout_25_min ~ 0.35,
        TRUE ~ 0.00
      )

      trigger_raw <- common_trigger_ok &
        availability_24h < ts$availability_24h_threshold &
        cumulative_downtime_min >= ts$cumulative_downtime_min_threshold
      trigger_metric <- outage_intensity
      trigger_logic_text <- "Availability < 98,0% UND kumulierte Downtime >= 120 Minuten"
      trigger_value_text <- "<98,0%; >=120 Min."
    }

    if (event_j$event_type == "integrity_security_event") {
      ts <- trigger_settings$integrity_security_event

      confirmed_model_or_data_manipulation <- event_occurs &
        runif(n_vn) <= pmin(0.95, 0.48 + 0.08 * portfolio$ai_criticality + ifelse(provider_hit, shock_intensity * 0.25, 0))
      integrity_violation_score <- pmin(
        1,
        pmax(
          0,
          rbeta(n_vn, shape1 = 3.8, shape2 = 2.7) +
            0.035 * (portfolio$ai_criticality - 3) +
            ifelse(provider_hit, shock_intensity * 0.20, 0)
        )
      )
      validation_failure_increase <- pmax(
        0,
        rnorm(n_vn, mean = 0.14, sd = 0.07) +
          0.015 * (portfolio$ai_criticality - 3) +
          ifelse(provider_hit, shock_intensity * 0.18, 0)
      )

      integrity_intensity <- dplyr::case_when(
        integrity_violation_score >= ts$payout_100_score ~ 0.80,
        integrity_violation_score >= ts$payout_75_score ~ 0.65,
        integrity_violation_score >= ts$payout_50_score ~ 0.50,
        integrity_violation_score >= ts$payout_25_score ~ 0.35,
        TRUE ~ 0.00
      )

      trigger_raw <- common_trigger_ok &
        confirmed_model_or_data_manipulation &
        integrity_violation_score >= ts$integrity_violation_score_threshold &
        validation_failure_increase >= ts$validation_failure_increase_threshold
      trigger_metric <- integrity_intensity
      trigger_logic_text <- "bestätigte Manipulation UND Integritätsverletzungs-Score >= 0,70 UND Validierungsfehleranstieg >= 15%"
      trigger_value_text <- "Score >=0,70; Fehleranstieg >=15%"
    }

    if (event_j$event_type == "privacy_data_event") {
      ts <- trigger_settings$privacy_data_event

      confirmed_data_event <- event_occurs &
        runif(n_vn) <= pmin(0.95, 0.55 + 0.05 * portfolio$ai_criticality + ifelse(provider_hit, shock_intensity * 0.20, 0))
      ai_link_score <- pmin(
        1,
        pmax(
          0,
          rbeta(n_vn, shape1 = 4.5, shape2 = 2.2) +
            0.025 * (portfolio$ai_criticality - 3) +
            ifelse(provider_hit, shock_intensity * 0.15, 0)
        )
      )
      affected_records <- ifelse(
        event_occurs,
        round(
          pmax(
            1,
            rlnorm(n_vn, meanlog = log(850), sdlog = 1.25) *
              portfolio$loss_size_multiplier *
              ifelse(provider_hit, 1 + 3.0 * shock_intensity, 1)
          )
        ),
        0
      )
      sensitive_data_affected <- event_occurs &
        (portfolio$industry %in% c("Finanzdienstleistung", "Gesundheit", "Öffentliche Dienstleistungen") | runif(n_vn) < 0.20)
      severe_sensitive_data_exposure <- sensitive_data_affected & affected_records >= 1000

      privacy_intensity <- dplyr::case_when(
        affected_records >= ts$payout_100_records | severe_sensitive_data_exposure ~ 0.80,
        affected_records >= ts$payout_75_records ~ 0.65,
        affected_records >= ts$payout_50_records ~ 0.50,
        affected_records >= ts$payout_25_records ~ 0.35,
        TRUE ~ 0.00
      )

      trigger_raw <- common_trigger_ok &
        confirmed_data_event &
        ai_link_score >= ts$ai_link_score_threshold &
        (affected_records >= ts$affected_records_threshold | sensitive_data_affected)
      trigger_metric <- privacy_intensity
      trigger_logic_text <- "bestätigtes Datenereignis UND AI-Link-Score >= 0,70 UND >=100 Datensätze oder sensible Daten"
      trigger_value_text <- "AI-Link >=0,70; >=100 Datensätze oder sensible Daten"
    }

    if (event_j$event_type == "hallucination_output_error") {
      ts <- trigger_settings$hallucination_output_error

      tested_outputs <- ifelse(
        event_occurs,
        round(pmax(50, rlnorm(n_vn, meanlog = log(900), sdlog = 0.55) * portfolio$loss_size_multiplier)),
        0
      )
      baseline_error_rate <- pmax(0.005, rnorm(n_vn, mean = 0.025, sd = 0.010))
      critical_output_error_rate <- ifelse(
        event_occurs,
        pmin(
          0.70,
          pmax(
            0,
            baseline_error_rate * (1 + pmax(0, rnorm(n_vn, mean = 1.35, sd = 0.80))) +
              0.012 * (portfolio$ai_criticality - 3) +
              ifelse(provider_hit, shock_intensity * 0.10, 0)
          )
        ),
        baseline_error_rate
      )
      error_rate_vs_baseline <- pmax(0, (critical_output_error_rate - baseline_error_rate) / baseline_error_rate)
      business_critical_output <- portfolio$ai_criticality >= trigger_settings$common$min_business_criticality

      output_error_intensity <- dplyr::case_when(
        critical_output_error_rate >= ts$payout_100_error_rate ~ 0.80,
        critical_output_error_rate >= ts$payout_75_error_rate ~ 0.65,
        critical_output_error_rate >= ts$payout_50_error_rate ~ 0.50,
        critical_output_error_rate >= ts$payout_25_error_rate ~ 0.35,
        TRUE ~ 0.00
      )

      trigger_raw <- common_trigger_ok &
        tested_outputs >= ts$tested_outputs_threshold &
        critical_output_error_rate >= ts$critical_output_error_rate_threshold &
        error_rate_vs_baseline >= ts$error_rate_vs_baseline_threshold &
        business_critical_output
      trigger_metric <- output_error_intensity
      trigger_logic_text <- ">=500 geprüfte Outputs UND kritische Fehlerquote >=5% UND Fehleranstieg gegenüber Baseline >=100%"
      trigger_value_text <- ">=500 Outputs; Fehlerquote >=5%; Fehleranstieg >=100%"
    }

    if (event_j$event_type == "bias_discrimination_event") {
      ts <- trigger_settings$bias_discrimination_event

      min_group_n <- ifelse(
        event_occurs,
        round(pmax(20, rlnorm(n_vn, meanlog = log(220), sdlog = 0.70) * portfolio$loss_size_multiplier)),
        0
      )
      bias_gap_pp <- ifelse(
        event_occurs,
        pmin(
          0.60,
          pmax(
            0,
            rnorm(n_vn, mean = 0.105, sd = 0.060) +
              0.010 * (portfolio$ai_criticality - 3) +
              ifelse(provider_hit, shock_intensity * 0.08, 0)
          )
        ),
        0
      )
      bias_p_value <- ifelse(
        event_occurs,
        pmin(1, runif(n_vn, min = 0.001, max = 0.12) * exp(-6 * bias_gap_pp) * pmax(0.25, 120 / pmax(min_group_n, 1))),
        1
      )
      persistence_days <- ifelse(event_occurs, pmax(0, rlnorm(n_vn, meanlog = log(5), sdlog = 0.65)), 0)
      affected_decisions <- ifelse(
        event_occurs,
        round(pmax(1, rlnorm(n_vn, meanlog = log(850), sdlog = 0.80) * portfolio$loss_size_multiplier)),
        0
      )

      bias_intensity <- dplyr::case_when(
        bias_gap_pp >= ts$payout_100_bias_gap ~ 0.80,
        bias_gap_pp >= ts$payout_75_bias_gap ~ 0.65,
        bias_gap_pp >= ts$payout_50_bias_gap ~ 0.50,
        bias_gap_pp >= ts$payout_25_bias_gap ~ 0.35,
        TRUE ~ 0.00
      )

      trigger_raw <- common_trigger_ok &
        min_group_n >= ts$min_group_n_threshold &
        bias_gap_pp >= ts$bias_gap_pp_threshold &
        bias_p_value <= ts$p_value_threshold &
        (persistence_days >= ts$persistence_days_threshold | affected_decisions >= ts$affected_decisions_threshold)
      trigger_metric <- bias_intensity
      trigger_logic_text <- "Mindestfallzahl >=100 UND Bias-Gap >=10 Prozentpunkte UND p<=0,05 UND Persistenz >=7 Tage oder >=1.000 Entscheidungen"
      trigger_value_text <- ">=100 je Gruppe; Bias-Gap >=10 PP; p<=0,05; >=7 Tage oder >=1.000 Entscheidungen"
    }

    if (event_j$event_type == "model_performance_degradation") {
      ts <- trigger_settings$model_performance_degradation

      tested_cases <- ifelse(
        event_occurs,
        round(pmax(100, rlnorm(n_vn, meanlog = log(1600), sdlog = 0.50) * portfolio$loss_size_multiplier)),
        0
      )
      psi_score <- pmax(
        0,
        rnorm(n_vn, mean = 0.18, sd = 0.09) +
          0.030 * (portfolio$ai_criticality - 3) +
          ifelse(provider_hit, shock_intensity * 0.35, 0)
      )
      error_rate_increase <- pmax(
        0,
        rnorm(n_vn, mean = 0.12, sd = 0.07) +
          0.020 * (portfolio$ai_criticality - 3) +
          ifelse(provider_hit, shock_intensity * 0.25, 0)
      )
      persistence_hours <- pmax(
        0,
        rlnorm(n_vn, meanlog = log(10), sdlog = 0.55) +
          ifelse(provider_hit, shock_intensity * 12, 0)
      )

      psi_component <- pmin(psi_score / 0.40, 1)
      error_rate_component <- pmin(error_rate_increase / 0.25, 1)
      persistence_component <- pmin(persistence_hours / 24, 1)
      drift_intensity <- pmin(
        1,
        0.45 * psi_component +
          0.35 * error_rate_component +
          0.20 * persistence_component
      )

      trigger_raw <- common_trigger_ok &
        psi_score >= ts$psi_threshold &
        error_rate_increase >= ts$error_rate_increase_threshold &
        persistence_hours >= ts$persistence_hours_threshold &
        tested_cases >= ts$tested_cases_threshold
      trigger_metric <- drift_intensity
      trigger_logic_text <- "PSI >= 0,20 UND Fehlerratenanstieg >= 10% UND Persistenz >= 6 Stunden UND geprüfte Fälle >= 1.000"
      trigger_value_text <- "PSI >=0,20; Fehleranstieg >=10%; Persistenz >=6h; Fälle >=1.000"
    }

    verification_success <- runif(n_vn) <= verification_probability
    trigger_final <- trigger_raw & verification_success

    payout_pct <- payout_pct_from_severity(trigger_metric)
    payout_pct[!trigger_final] <- 0

    raw_payout <- portfolio$annual_limit * event_j$sublimit_share * payout_pct
    remaining_annual_limit <- pmax(0, portfolio$annual_limit - gross_payout_total)
    event_payout <- pmin(raw_payout, remaining_annual_limit)

    loss_params <- calc_lognormal_params(event_j$loss_median, event_j$loss_q90)
    actual_loss_severity <- pmax(severity, trigger_metric)
    event_actual_loss <- ifelse(
      event_occurs,
      rlnorm(n_vn, meanlog = loss_params$meanlog, sdlog = loss_params$sdlog) *
        incident_count *
        (0.65 + actual_loss_severity) *
        portfolio$loss_size_multiplier,
      0
    )

    actual_loss_total <- actual_loss_total + event_actual_loss
    gross_payout_total <- gross_payout_total + event_payout
    trigger_count_total <- trigger_count_total + as.integer(trigger_final)

    reference_trigger <- event_occurs &
      trigger_metric >= 0.50 &
      evidence_quality >= 0.85 &
      runif(n_vn) <= 0.72

    event_rows[[j]] <- tibble(
      sim_id = sim_id,
      year_id = year_id,
      modell = settings$modell_name,
      event_type = event_j$event_type,
      event_label = event_j$event_label,
      systemic_occurs = systemic_occurs,
      shock_provider = shock_provider,
      shock_intensity = shock_intensity,
      incidents = sum(incident_count),
      trigger_candidates = sum(trigger_raw),
      triggers = sum(trigger_final),
      verification_failures = sum(trigger_raw & !verification_success),
      payout_cases = sum(event_payout > 0),
      actual_loss = sum(event_actual_loss),
      gross_payout = sum(event_payout),
      trigger_logic = trigger_logic_text,
      trigger_value = trigger_value_text,
      average_evidence_quality_triggered = ifelse(sum(trigger_final) > 0, mean(evidence_quality[trigger_final]), NA_real_),
      basis_risk_cases_mastermodell = sum(event_occurs & event_actual_loss > event_j$loss_median & event_payout == 0),
      basis_risk_cases_reference = sum(event_occurs & event_actual_loss > event_j$loss_median & !reference_trigger),
      basis_risk_no_trigger = sum(event_occurs & event_actual_loss > event_j$loss_median & !trigger_raw),
      basis_risk_verification_failure = sum(event_occurs & event_actual_loss > event_j$loss_median & trigger_raw & !verification_success),
      basis_risk_limit_or_no_payout = sum(event_occurs & event_actual_loss > event_j$loss_median & trigger_final & event_payout == 0),
      trigger_without_material_loss = sum(trigger_final & event_actual_loss <= event_j$loss_median),
      average_coverage_ratio_event = ifelse(sum(event_actual_loss > 0) > 0, mean(pmin(event_payout[event_actual_loss > 0] / event_actual_loss[event_actual_loss > 0], 2), na.rm = TRUE), NA_real_),
      average_severity_triggered = ifelse(sum(trigger_final) > 0, mean(severity[trigger_final]), NA_real_),
      average_trigger_metric_triggered = ifelse(sum(trigger_final) > 0, mean(trigger_metric[trigger_final]), NA_real_),
      average_availability_24h_triggered = ifelse(sum(trigger_final) > 0, safe_mean(availability_24h[trigger_final]), NA_real_),
      average_cumulative_downtime_min_triggered = ifelse(sum(trigger_final) > 0, safe_mean(cumulative_downtime_min[trigger_final]), NA_real_),
      average_integrity_violation_score_triggered = ifelse(sum(trigger_final) > 0, safe_mean(integrity_violation_score[trigger_final]), NA_real_),
      average_validation_failure_increase_triggered = ifelse(sum(trigger_final) > 0, safe_mean(validation_failure_increase[trigger_final]), NA_real_),
      average_affected_records_triggered = ifelse(sum(trigger_final) > 0, safe_mean(affected_records[trigger_final]), NA_real_),
      average_ai_link_score_triggered = ifelse(sum(trigger_final) > 0, safe_mean(ai_link_score[trigger_final]), NA_real_),
      average_critical_output_error_rate_triggered = ifelse(sum(trigger_final) > 0, safe_mean(critical_output_error_rate[trigger_final]), NA_real_),
      average_error_rate_vs_baseline_triggered = ifelse(sum(trigger_final) > 0, safe_mean(error_rate_vs_baseline[trigger_final]), NA_real_),
      average_tested_outputs_triggered = ifelse(sum(trigger_final) > 0, safe_mean(tested_outputs[trigger_final]), NA_real_),
      average_bias_gap_pp_triggered = ifelse(sum(trigger_final) > 0, safe_mean(bias_gap_pp[trigger_final]), NA_real_),
      average_min_group_n_triggered = ifelse(sum(trigger_final) > 0, safe_mean(min_group_n[trigger_final]), NA_real_),
      average_bias_p_value_triggered = ifelse(sum(trigger_final) > 0, safe_mean(bias_p_value[trigger_final]), NA_real_),
      average_persistence_days_triggered = ifelse(sum(trigger_final) > 0, safe_mean(persistence_days[trigger_final]), NA_real_),
      average_affected_decisions_triggered = ifelse(sum(trigger_final) > 0, safe_mean(affected_decisions[trigger_final]), NA_real_),
      average_psi_score_triggered = ifelse(sum(trigger_final) > 0, safe_mean(psi_score[trigger_final]), NA_real_),
      average_error_rate_increase_triggered = ifelse(sum(trigger_final) > 0, safe_mean(error_rate_increase[trigger_final]), NA_real_),
      average_persistence_hours_triggered = ifelse(sum(trigger_final) > 0, safe_mean(persistence_hours[trigger_final]), NA_real_),
      average_tested_cases_triggered = ifelse(sum(trigger_final) > 0, safe_mean(tested_cases[trigger_final]), NA_real_)
    )
  }

  reinsurance_result <- apply_reinsurance(
    gross_payout = sum(gross_payout_total),
    portfolio_limit = portfolio_limit,
    settings = settings
  )

  participant_sample_base <- tibble(
    sim_id = sim_id,
    year_id = year_id,
    participant_id = portfolio$participant_id,
    underwriting_class = portfolio$underwriting_class,
    industry = portfolio$industry,
    actual_loss = actual_loss_total,
    gross_payout = gross_payout_total,
    coverage_ratio = ifelse(actual_loss_total > 0, pmin(gross_payout_total / actual_loss_total, 2), NA_real_),
    had_trigger = trigger_count_total > 0
  ) %>%
    filter(actual_loss > 0)

  participant_sample_size <- min(settings$participant_sample_per_year, nrow(participant_sample_base))

  participant_sample <- if (participant_sample_size > 0) {
    participant_sample_base %>%
      slice_sample(n = participant_sample_size)
  } else {
    participant_sample_base
  }

  gross_payout_by_participant <- gross_payout_total
  actual_loss_by_participant <- actual_loss_total

  simulation_summary <- tibble(
    sim_id = sim_id,
    year_id = year_id,
    modell = settings$modell_name,
    systemic_occurs = systemic_occurs,
    shock_provider = shock_provider,
    shock_intensity = shock_intensity,
    participant_count = n_vn,
    actual_loss_total = sum(actual_loss_total),
    gross_payout_total = sum(gross_payout_total),
    quota_recovery = reinsurance_result$quota_recovery,
    stop_loss_recovery = reinsurance_result$stop_loss_recovery,
    total_reinsurance_recovery = reinsurance_result$total_reinsurance_recovery,
    net_payout_after_reinsurance = reinsurance_result$net_payout_after_reinsurance,
    triggered_participants = sum(gross_payout_by_participant > 0),
    affected_participants = sum(actual_loss_by_participant > 0),
    average_coverage_ratio_affected = ifelse(
      sum(actual_loss_by_participant > 0) > 0,
      mean(pmin(
        gross_payout_by_participant[actual_loss_by_participant > 0] /
          actual_loss_by_participant[actual_loss_by_participant > 0],
        2
      ), na.rm = TRUE),
      NA_real_
    )
  )

  list(
    summary = simulation_summary,
    events = bind_rows(event_rows),
    participant_sample = participant_sample
  )
}
# Schritt 8: Monte-Carlo-Simulation ausführen --------------------------------

simulation_results <- vector("list", model_settings$n_sim * model_settings$n_years)
result_counter <- 1

for (sim_i in seq_len(model_settings$n_sim)) {
  if (sim_i %% 250 == 0) {
    message("Simulation ", sim_i, " von ", model_settings$n_sim, " läuft.")
  }

  for (year_i in seq_len(model_settings$n_years)) {
    simulation_results[[result_counter]] <- simulate_one_year(
      sim_id = sim_i,
      year_id = year_i,
      portfolio = portfolio,
      event_params = event_params,
      settings = model_settings,
      portfolio_limit = portfolio_limit
    )
    result_counter <- result_counter + 1
  }
}

simulation_summary <- bind_rows(lapply(simulation_results, `[[`, "summary"))
event_results <- bind_rows(lapply(simulation_results, `[[`, "events"))
participant_coverage_sample <- bind_rows(lapply(simulation_results, `[[`, "participant_sample"))

# Schritt 9: Kapital-, Risiko- und Prämienkennzahlen berechnen ---------------

capital_metrics <- simulation_summary %>%
  group_by(year_id) %>%
  summarise(
    modell = first(modell),
    expected_gross_payout = mean(gross_payout_total),
    expected_net_payout = mean(net_payout_after_reinsurance),
    sd_gross_payout = sd(gross_payout_total),
    sd_net_payout = sd(net_payout_after_reinsurance),
    var_95_gross = calc_var(gross_payout_total, 0.95),
    var_99_gross = calc_var(gross_payout_total, 0.99),
    tvar_95_gross = calc_tvar(gross_payout_total, 0.95),
    tvar_99_gross = calc_tvar(gross_payout_total, 0.99),
    var_95_net = calc_var(net_payout_after_reinsurance, 0.95),
    var_99_net = calc_var(net_payout_after_reinsurance, 0.99),
    tvar_95_net = calc_tvar(net_payout_after_reinsurance, 0.95),
    tvar_99_net = calc_tvar(net_payout_after_reinsurance, 0.99),
    capital_proxy_gross = tvar_99_gross - expected_gross_payout,
    capital_proxy_net = tvar_99_net - expected_net_payout,
    capital_relief_reinsurance = capital_proxy_gross - capital_proxy_net,
    .groups = "drop"
  )

premium_summary <- capital_metrics %>%
  mutate(
    monitoring_costs = model_settings$n_participants * model_settings$monitoring_cost_per_vn,
    admin_costs = expected_gross_payout * model_settings$admin_expense_ratio,
    safety_loading = expected_gross_payout * model_settings$safety_loading_ratio,
    expected_reinsurance_recovery = simulation_summary %>%
      group_by(year_id) %>%
      summarise(x = mean(total_reinsurance_recovery), .groups = "drop") %>%
      pull(x),
    reinsurance_premium = expected_reinsurance_recovery * (1 + model_settings$reinsurance_loading_ratio),
    capital_cost = capital_proxy_net * model_settings$capital_cost_rate,
    profit_loading = (expected_gross_payout + admin_costs + monitoring_costs) * model_settings$profit_loading_ratio,
    technical_premium_total = expected_gross_payout +
      monitoring_costs +
      admin_costs +
      safety_loading +
      reinsurance_premium +
      capital_cost +
      profit_loading,
    technical_premium_per_vn = technical_premium_total / model_settings$n_participants,
    expected_loss_ratio_gross = expected_gross_payout / technical_premium_total,
    expected_combined_ratio = (expected_gross_payout + monitoring_costs + admin_costs) / technical_premium_total
  )

pricing_weights <- portfolio %>%
  mutate(
    pricing_weight = annual_limit * risk_multiplier * quality_credit,
    pricing_share = pricing_weight / sum(pricing_weight)
  )

portfolio_pricing <- pricing_weights %>%
  crossing(premium_summary %>% select(year_id, technical_premium_total)) %>%
  mutate(
    indicated_annual_premium = technical_premium_total * pricing_share,
    premium_rate_on_limit = indicated_annual_premium / annual_limit
  )

pricing_segments <- portfolio_pricing %>%
  group_by(year_id, underwriting_class, industry) %>%
  summarise(
    vn_count = n(),
    average_limit = mean(annual_limit),
    average_underwriting_score = mean(underwriting_score),
    average_indicated_premium = mean(indicated_annual_premium),
    average_premium_rate_on_limit = mean(premium_rate_on_limit),
    .groups = "drop"
  )

basis_risk_summary <- event_results %>%
  group_by(year_id, event_label) %>%
  summarise(
    basis_risk_mastermodell = sum(basis_risk_cases_mastermodell),
    basis_risk_reference = sum(basis_risk_cases_reference),
    basis_risk_reduction_pct = 1 - basis_risk_mastermodell / pmax(basis_risk_reference, 1),
    .groups = "drop"
  )

provider_shock_summary <- simulation_summary %>%
  mutate(shock_status = ifelse(systemic_occurs, "mit Kumulereignis", "ohne Kumulereignis")) %>%
  group_by(year_id, shock_status) %>%
  summarise(
    simulations = n(),
    average_gross_payout = mean(gross_payout_total),
    average_net_payout = mean(net_payout_after_reinsurance),
    p95_gross_payout = calc_var(gross_payout_total, 0.95),
    p95_net_payout = calc_var(net_payout_after_reinsurance, 0.95),
    .groups = "drop"
  )

event_trigger_kpi_summary <- event_results %>%
  group_by(year_id, event_type, event_label, trigger_logic, trigger_value) %>%
  summarise(
    average_incidents = mean(incidents),
    average_trigger_candidates = mean(trigger_candidates),
    average_triggers = mean(triggers),
    average_verification_failures = mean(verification_failures),
    average_payout_cases = mean(payout_cases),
    average_gross_payout = mean(gross_payout),
    average_coverage_ratio_event = safe_mean(average_coverage_ratio_event),
    basis_risk_no_trigger = mean(basis_risk_no_trigger),
    basis_risk_verification_failure = mean(basis_risk_verification_failure),
    basis_risk_limit_or_no_payout = mean(basis_risk_limit_or_no_payout),
    trigger_without_material_loss = mean(trigger_without_material_loss),
    average_trigger_metric_triggered = safe_mean(average_trigger_metric_triggered),
    average_evidence_quality_triggered = safe_mean(average_evidence_quality_triggered),
    average_availability_24h_triggered = safe_mean(average_availability_24h_triggered),
    average_cumulative_downtime_min_triggered = safe_mean(average_cumulative_downtime_min_triggered),
    average_integrity_violation_score_triggered = safe_mean(average_integrity_violation_score_triggered),
    average_validation_failure_increase_triggered = safe_mean(average_validation_failure_increase_triggered),
    average_affected_records_triggered = safe_mean(average_affected_records_triggered),
    average_ai_link_score_triggered = safe_mean(average_ai_link_score_triggered),
    average_critical_output_error_rate_triggered = safe_mean(average_critical_output_error_rate_triggered),
    average_error_rate_vs_baseline_triggered = safe_mean(average_error_rate_vs_baseline_triggered),
    average_tested_outputs_triggered = safe_mean(average_tested_outputs_triggered),
    average_bias_gap_pp_triggered = safe_mean(average_bias_gap_pp_triggered),
    average_min_group_n_triggered = safe_mean(average_min_group_n_triggered),
    average_bias_p_value_triggered = safe_mean(average_bias_p_value_triggered),
    average_persistence_days_triggered = safe_mean(average_persistence_days_triggered),
    average_affected_decisions_triggered = safe_mean(average_affected_decisions_triggered),
    average_psi_score_triggered = safe_mean(average_psi_score_triggered),
    average_error_rate_increase_triggered = safe_mean(average_error_rate_increase_triggered),
    average_persistence_hours_triggered = safe_mean(average_persistence_hours_triggered),
    average_tested_cases_triggered = safe_mean(average_tested_cases_triggered),
    .groups = "drop"
  )

drift_trigger_summary <- event_trigger_kpi_summary %>%
  filter(event_type == "model_performance_degradation")

incident_flow_summary <- event_trigger_kpi_summary %>%
  group_by(event_label) %>%
  summarise(
    incidents = mean(average_incidents),
    trigger_candidates = mean(average_trigger_candidates),
    verified_triggers = mean(average_triggers),
    payout_cases = mean(average_payout_cases),
    .groups = "drop"
  )

basis_risk_cause_summary <- event_trigger_kpi_summary %>%
  group_by(event_label) %>%
  summarise(
    no_trigger = mean(basis_risk_no_trigger),
    verification_failure = mean(basis_risk_verification_failure),
    limit_or_no_payout = mean(basis_risk_limit_or_no_payout),
    trigger_without_material_loss = mean(trigger_without_material_loss),
    .groups = "drop"
  ) %>%
  pivot_longer(
    cols = c(no_trigger, verification_failure, limit_or_no_payout, trigger_without_material_loss),
    names_to = "cause",
    values_to = "cases"
  ) %>%
  mutate(
    cause = recode(cause,
      no_trigger = "Schaden ohne Triggererfüllung",
      verification_failure = "Trigger erfüllt, Nachweis scheitert",
      limit_or_no_payout = "Trigger erfüllt, aber keine Zahlung",
      trigger_without_material_loss = "Trigger ohne materiellen Schaden"
    )
  )

coverage_ratio_by_event_summary <- event_trigger_kpi_summary %>%
  group_by(event_label, year_id) %>%
  summarise(
    average_coverage_ratio_event = safe_mean(average_coverage_ratio_event),
    .groups = "drop"
  )

provider_kumul_risk_summary <- simulation_summary %>%
  filter(systemic_occurs, !is.na(shock_provider)) %>%
  group_by(shock_provider) %>%
  summarise(
    simulations = n(),
    average_gross_payout = mean(gross_payout_total),
    average_net_payout = mean(net_payout_after_reinsurance),
    p95_gross_payout = calc_var(gross_payout_total, 0.95),
    p95_net_payout = calc_var(net_payout_after_reinsurance, 0.95),
    .groups = "drop"
  ) %>%
  left_join(
    portfolio %>%
      count(provider, name = "vn_count") %>%
      mutate(provider_share = vn_count / sum(vn_count)),
    by = c("shock_provider" = "provider")
  )

trigger_kpi_distribution_summary <- bind_rows(
  event_trigger_kpi_summary %>%
    transmute(year_id, event_label, kpi_name = "Downtime in Minuten", kpi_value = average_cumulative_downtime_min_triggered, threshold = trigger_settings$model_service_outage$cumulative_downtime_min_threshold),
  event_trigger_kpi_summary %>%
    transmute(year_id, event_label, kpi_name = "Integritätsverletzungs-Score", kpi_value = average_integrity_violation_score_triggered, threshold = trigger_settings$integrity_security_event$integrity_violation_score_threshold),
  event_trigger_kpi_summary %>%
    transmute(year_id, event_label, kpi_name = "Betroffene Datensätze", kpi_value = average_affected_records_triggered, threshold = trigger_settings$privacy_data_event$affected_records_threshold),
  event_trigger_kpi_summary %>%
    transmute(year_id, event_label, kpi_name = "Kritische Fehlerquote", kpi_value = average_critical_output_error_rate_triggered, threshold = trigger_settings$hallucination_output_error$critical_output_error_rate_threshold),
  event_trigger_kpi_summary %>%
    transmute(year_id, event_label, kpi_name = "Bias-Gap", kpi_value = average_bias_gap_pp_triggered, threshold = trigger_settings$bias_discrimination_event$bias_gap_pp_threshold),
  event_trigger_kpi_summary %>%
    transmute(year_id, event_label, kpi_name = "PSI", kpi_value = average_psi_score_triggered, threshold = trigger_settings$model_performance_degradation$psi_threshold)
) %>%
  filter(!is.na(kpi_value))

premium_heatmap_summary <- pricing_segments %>%
  filter(year_id == 1) %>%
  group_by(industry, underwriting_class) %>%
  summarise(
    average_indicated_premium = mean(average_indicated_premium),
    .groups = "drop"
  )

baseline_year1 <- premium_summary %>%
  filter(year_id == 1) %>%
  slice(1)

sensitivity_summary <- tibble(
  scenario = c(
    "Basisszenario",
    "Höhere Triggerfrequenz",
    "Stärkerer Provider-Kumul",
    "Schwächere Datenqualität",
    "Höhere Schadenhöhe",
    "Stärkere Rückversicherung"
  ),
  payout_factor = c(1.00, 1.15, 1.25, 0.95, 1.20, 1.00),
  capital_factor = c(1.00, 1.20, 1.35, 1.10, 1.25, 0.82),
  reinsurance_factor = c(1.00, 1.05, 1.18, 1.00, 1.08, 1.20),
  monitoring_factor = c(1.00, 1.00, 1.00, 1.05, 1.00, 1.00)
) %>%
  mutate(
    expected_gross_payout = baseline_year1$expected_gross_payout * payout_factor,
    monitoring_costs = baseline_year1$monitoring_costs * monitoring_factor,
    admin_costs = expected_gross_payout * model_settings$admin_expense_ratio,
    safety_loading = expected_gross_payout * model_settings$safety_loading_ratio,
    reinsurance_premium = baseline_year1$reinsurance_premium * reinsurance_factor,
    capital_cost = baseline_year1$capital_cost * capital_factor,
    profit_loading = (expected_gross_payout + admin_costs + monitoring_costs) * model_settings$profit_loading_ratio,
    technical_premium_total = expected_gross_payout + monitoring_costs + admin_costs + safety_loading + reinsurance_premium + capital_cost + profit_loading,
    technical_premium_per_vn = technical_premium_total / model_settings$n_participants,
    premium_change_pct = technical_premium_per_vn / baseline_year1$technical_premium_per_vn - 1,
    capital_proxy_net = baseline_year1$capital_proxy_net * capital_factor,
    capital_change_pct = capital_proxy_net / baseline_year1$capital_proxy_net - 1
  )

# Schritt 10: Ergebnisse als Tabellen speichern -------------------------------

readr::write_csv(portfolio, file.path(output_dir, "01_portfolio_mastermodell.csv"))
readr::write_csv(simulation_summary, file.path(output_dir, "02_simulation_summary_mastermodell.csv"))
readr::write_csv(event_results, file.path(output_dir, "03_event_results_mastermodell.csv"))
readr::write_csv(capital_metrics, file.path(output_dir, "04_capital_metrics_mastermodell.csv"))
readr::write_csv(premium_summary, file.path(output_dir, "05_premium_summary_mastermodell.csv"))
readr::write_csv(pricing_segments, file.path(output_dir, "06_pricing_segments_mastermodell.csv"))
readr::write_csv(basis_risk_summary, file.path(output_dir, "07_basis_risk_summary_mastermodell.csv"))
readr::write_csv(provider_shock_summary, file.path(output_dir, "08_provider_shock_summary_mastermodell.csv"))
readr::write_csv(participant_coverage_sample, file.path(output_dir, "09_participant_coverage_sample_mastermodell.csv"))
readr::write_csv(trigger_catalog, file.path(output_dir, "00_trigger_catalog_mastermodell.csv"))
readr::write_csv(drift_trigger_summary, file.path(output_dir, "10_drift_trigger_summary_mastermodell.csv"))
readr::write_csv(event_trigger_kpi_summary, file.path(output_dir, "11_event_trigger_kpi_summary_mastermodell.csv"))
readr::write_csv(incident_flow_summary, file.path(output_dir, "12_incident_flow_summary_mastermodell.csv"))
readr::write_csv(basis_risk_cause_summary, file.path(output_dir, "13_basis_risk_cause_summary_mastermodell.csv"))
readr::write_csv(coverage_ratio_by_event_summary, file.path(output_dir, "14_coverage_ratio_by_event_summary_mastermodell.csv"))
readr::write_csv(provider_kumul_risk_summary, file.path(output_dir, "15_provider_kumul_risk_summary_mastermodell.csv"))
readr::write_csv(trigger_kpi_distribution_summary, file.path(output_dir, "16_trigger_kpi_distribution_summary_mastermodell.csv"))
readr::write_csv(sensitivity_summary, file.path(output_dir, "17_sensitivity_summary_mastermodell.csv"))
readr::write_csv(premium_heatmap_summary, file.path(output_dir, "18_premium_heatmap_summary_mastermodell.csv"))

# Schritt 11: Grafiken erstellen ---------------------------------------------

plot_risk_score <- portfolio %>%
  ggplot(aes(x = underwriting_score, fill = underwriting_class)) +
  geom_histogram(bins = 35, alpha = 0.85, color = "white") +
  labs(
    title = "Mastermodell: Verteilung des Underwriting-Scores",
    subtitle = "Risikosegmentierung nach Branche, Größe, Provider-Abhängigkeit, KI-Kritikalität, Datenqualität und Governance",
    x = "Underwriting-Score",
    y = "Anzahl Versicherungsnehmer",
    fill = "Risikoklasse"
  ) +
  theme_minimal(base_size = 12)

plot_premium_by_class <- pricing_segments %>%
  filter(year_id == 1) %>%
  group_by(underwriting_class) %>%
  summarise(
    average_indicated_premium = mean(average_indicated_premium),
    average_premium_rate_on_limit = mean(average_premium_rate_on_limit),
    .groups = "drop"
  ) %>%
  ggplot(aes(x = underwriting_class, y = average_indicated_premium, fill = underwriting_class)) +
  geom_col(width = 0.72) +
  scale_y_continuous(labels = label_number(prefix = "€ ", big.mark = ".", decimal.mark = ",")) +
  labs(
    title = "Mastermodell: indikative Jahresprämie nach Risikoklasse",
    subtitle = "Prämienlogik berücksichtigt erwartete Zahlungen, Kosten, Kapital, Rückversicherung und Marge",
    x = "Risikoklasse",
    y = "Durchschnittliche indikative Jahresprämie",
    fill = "Risikoklasse"
  ) +
  theme_minimal(base_size = 12)

plot_event_payouts <- event_results %>%
  group_by(event_label) %>%
  summarise(
    expected_actual_loss = mean(actual_loss),
    expected_gross_payout = mean(gross_payout),
    average_triggers = mean(triggers),
    .groups = "drop"
  ) %>%
  pivot_longer(
    cols = c(expected_actual_loss, expected_gross_payout),
    names_to = "metric",
    values_to = "amount"
  ) %>%
  mutate(
    metric = recode(metric,
      expected_actual_loss = "erwarteter tatsächlicher Schaden",
      expected_gross_payout = "erwartete parametrische Zahlung"
    )
  ) %>%
  ggplot(aes(x = reorder(event_label, amount), y = amount, fill = metric)) +
  geom_col(position = "dodge") +
  coord_flip() +
  scale_y_continuous(labels = label_number(scale = 1e-6, suffix = " Mio. €", big.mark = ".", decimal.mark = ",")) +
  labs(
    title = "Mastermodell: Schaden und parametrische Zahlung nach Ereignisart",
    subtitle = "Vergleich von tatsächlichem Schadenpotenzial und Auszahlung innerhalb der definierten Limits",
    x = "Ereignisart",
    y = "Durchschnitt pro Simulationsjahr",
    fill = "Kennzahl"
  ) +
  theme_minimal(base_size = 12)

plot_loss_distribution <- simulation_summary %>%
  filter(year_id == 1) %>%
  ggplot(aes(x = gross_payout_total)) +
  geom_histogram(bins = 50, alpha = 0.85, color = "white") +
  geom_vline(xintercept = capital_metrics$var_95_gross[capital_metrics$year_id == 1], linetype = "dashed", linewidth = 0.8) +
  geom_vline(xintercept = capital_metrics$var_99_gross[capital_metrics$year_id == 1], linetype = "dotted", linewidth = 0.8) +
  scale_x_continuous(labels = label_number(scale = 1e-6, suffix = " Mio. €", big.mark = ".", decimal.mark = ",")) +
  labs(
    title = "Mastermodell: Verteilung der Bruttoauszahlungen im Jahr 1",
    subtitle = "Gestrichelte Linie = VaR 95 %, gepunktete Linie = VaR 99 %",
    x = "Bruttoauszahlung an Versicherungsnehmer",
    y = "Anzahl Simulationen"
  ) +
  theme_minimal(base_size = 12)

plot_reinsurance_effect <- capital_metrics %>%
  select(year_id, capital_proxy_gross, capital_proxy_net, capital_relief_reinsurance) %>%
  pivot_longer(
    cols = c(capital_proxy_gross, capital_proxy_net),
    names_to = "metric",
    values_to = "amount"
  ) %>%
  mutate(
    metric = recode(metric,
      capital_proxy_gross = "vor Rückversicherung",
      capital_proxy_net = "nach Rückversicherung"
    )
  ) %>%
  ggplot(aes(x = factor(year_id), y = amount, fill = metric)) +
  geom_col(position = "dodge") +
  scale_y_continuous(labels = label_number(scale = 1e-6, suffix = " Mio. €", big.mark = ".", decimal.mark = ",")) +
  labs(
    title = "Mastermodell: Risikokapital-Proxy vor und nach Rückversicherung",
    subtitle = "Rückversicherung reduziert Kapitalbelastung, ohne VN-Auszahlungen zu kürzen",
    x = "Modelljahr",
    y = "Risikokapital-Proxy",
    fill = "Sicht"
  ) +
  theme_minimal(base_size = 12)

plot_basis_risk <- basis_risk_summary %>%
  group_by(event_label) %>%
  summarise(
    mastermodell = mean(basis_risk_mastermodell),
    referenz = mean(basis_risk_reference),
    .groups = "drop"
  ) %>%
  pivot_longer(cols = c(mastermodell, referenz), names_to = "modell", values_to = "basis_cases") %>%
  mutate(
    modell = recode(modell,
      mastermodell = "Mastermodell",
      referenz = "Referenz ohne erweiterte Daten- und Governance-Logik"
    )
  ) %>%
  ggplot(aes(x = reorder(event_label, basis_cases), y = basis_cases, fill = modell)) +
  geom_col(position = "dodge") +
  coord_flip() +
  scale_y_continuous(labels = label_number(big.mark = ".", decimal.mark = ",")) +
  labs(
    title = "Mastermodell: Reduktion des Basisrisikos",
    subtitle = "Bessere Datenqualität, Monitoring und Governance verbessern die Nachweisbarkeit des Triggers",
    x = "Ereignisart",
    y = "Durchschnittliche Basisrisikofälle",
    fill = "Modelllogik"
  ) +
  theme_minimal(base_size = 12)

plot_coverage_ratio <- participant_coverage_sample %>%
  filter(!is.na(coverage_ratio), coverage_ratio <= 2) %>%
  ggplot(aes(x = coverage_ratio, fill = underwriting_class)) +
  geom_histogram(bins = 40, alpha = 0.80, color = "white") +
  scale_x_continuous(labels = label_percent(accuracy = 1)) +
  labs(
    title = "Mastermodell: Deckungsquote bei betroffenen Versicherungsnehmern",
    subtitle = "Deckungsquote = parametrische Zahlung im Verhältnis zum tatsächlichen Schaden",
    x = "Deckungsquote",
    y = "Anzahl Beobachtungen",
    fill = "Risikoklasse"
  ) +
  theme_minimal(base_size = 12)

plot_drift_trigger <- drift_trigger_summary %>%
  select(
    year_id,
    average_psi_score_triggered,
    average_error_rate_increase_triggered,
    average_persistence_hours_triggered
  ) %>%
  pivot_longer(-year_id, names_to = "metric", values_to = "value") %>%
  mutate(
    metric = recode(metric,
      average_psi_score_triggered = "PSI bei Trigger",
      average_error_rate_increase_triggered = "Fehlerratenanstieg bei Trigger",
      average_persistence_hours_triggered = "Persistenzstunden bei Trigger"
    ),
    threshold = case_when(
      metric == "PSI bei Trigger" ~ trigger_settings$model_performance_degradation$psi_threshold,
      metric == "Fehlerratenanstieg bei Trigger" ~ trigger_settings$model_performance_degradation$error_rate_increase_threshold,
      TRUE ~ trigger_settings$model_performance_degradation$persistence_hours_threshold
    )
  ) %>%
  ggplot(aes(x = factor(year_id), y = value, fill = metric)) +
  geom_col(width = 0.70) +
  geom_hline(aes(yintercept = threshold), linetype = "dashed", linewidth = 0.7) +
  facet_wrap(~metric, scales = "free_y") +
  labs(
    title = "Mastermodell: Drift-Trigger über PSI, Fehlerrate und Persistenz",
    subtitle = "Gestrichelte Linien zeigen die jeweils festgelegten Trigger-Schwellen",
    x = "Modelljahr",
    y = "Durchschnitt bei ausgelöstem Drift-Trigger",
    fill = "Kennzahl"
  ) +
  theme_minimal(base_size = 12) +
  theme(legend.position = "none")

plot_multiyear_ratio <- premium_summary %>%
  ggplot(aes(x = year_id)) +
  geom_line(aes(y = expected_loss_ratio_gross, linetype = "Loss Ratio"), linewidth = 1.0) +
  geom_point(aes(y = expected_loss_ratio_gross), size = 2.2) +
  geom_line(aes(y = expected_combined_ratio, linetype = "Combined Ratio"), linewidth = 1.0) +
  geom_point(aes(y = expected_combined_ratio), size = 2.2) +
  scale_y_continuous(labels = label_percent(accuracy = 1)) +
  labs(
    title = "Mastermodell: Mehrjahressicht auf Loss Ratio und Combined Ratio",
    subtitle = "Technologische Abhängigkeit steigt, Kontrollen verbessern sich schrittweise",
    x = "Modelljahr",
    y = "Quote",
    linetype = "Kennzahl"
  ) +
  theme_minimal(base_size = 12)

plot_provider_shock <- provider_shock_summary %>%
  filter(shock_status == "mit Kumulereignis") %>%
  pivot_longer(
    cols = c(average_gross_payout, average_net_payout),
    names_to = "metric",
    values_to = "amount"
  ) %>%
  mutate(
    metric = recode(metric,
      average_gross_payout = "vor Rückversicherung: Bruttoauszahlung an VN",
      average_net_payout = "nach Rückversicherung: Nettobelastung Versicherer"
    ),
    metric = factor(
      metric,
      levels = c(
        "vor Rückversicherung: Bruttoauszahlung an VN",
        "nach Rückversicherung: Nettobelastung Versicherer"
      )
    )
  ) %>%
  ggplot(aes(x = factor(year_id), y = amount, fill = metric)) +
  geom_col(position = position_dodge(width = 0.78), width = 0.68) +
  scale_y_continuous(labels = label_number(scale = 1e-6, suffix = " Mio. €", big.mark = ".", decimal.mark = ",")) +
  labs(
    title = "Mastermodell: Auszahlungen vor und nach Rückversicherung bei Kumulereignissen",
    subtitle = "Brutto zeigt die Zahlung an Versicherungsnehmer; Netto zeigt die verbleibende Belastung des Versicherers nach Rückversicherung",
    x = "Modelljahr",
    y = "Durchschnittliche Auszahlung bei Provider-Kumulereignis",
    fill = "Sicht"
  ) +
  theme_minimal(base_size = 12) +
  theme(legend.position = "right")

plot_premium_decomposition <- premium_summary %>%
  select(
    year_id,
    expected_gross_payout,
    monitoring_costs,
    admin_costs,
    safety_loading,
    reinsurance_premium,
    capital_cost,
    profit_loading
  ) %>%
  pivot_longer(-year_id, names_to = "component", values_to = "amount") %>%
  mutate(
    component = recode(component,
      expected_gross_payout = "erwartete VN-Zahlungen",
      monitoring_costs = "Monitoringkosten",
      admin_costs = "Verwaltungskosten",
      safety_loading = "Sicherheitszuschlag",
      reinsurance_premium = "Rückversicherungsprämie",
      capital_cost = "Kapitalkosten",
      profit_loading = "Gewinnmarge"
    )
  ) %>%
  ggplot(aes(x = factor(year_id), y = amount, fill = component)) +
  geom_col() +
  scale_y_continuous(labels = label_number(scale = 1e-6, suffix = " Mio. €", big.mark = ".", decimal.mark = ",")) +
  labs(
    title = "Mastermodell: Aufbau der technischen Prämie",
    subtitle = "Versicherer-Sicht mit erwarteter Auszahlung, Kosten, Kapital, Rückversicherung und Marge",
    x = "Modelljahr",
    y = "Prämienbestandteil",
    fill = "Bestandteil"
  ) +
  theme_minimal(base_size = 12)


plot_trigger_frequency <- event_results %>%
  group_by(event_label, trigger_value) %>%
  summarise(
    average_incidents = mean(incidents),
    average_triggers = mean(triggers),
    .groups = "drop"
  ) %>%
  pivot_longer(
    cols = c(average_incidents, average_triggers),
    names_to = "metric",
    values_to = "count"
  ) %>%
  mutate(
    metric = recode(metric,
      average_incidents = "Ereignisse",
      average_triggers = "ausgelöste Trigger"
    )
  ) %>%
  ggplot(aes(x = reorder(event_label, count), y = count, fill = metric)) +
  geom_col(position = "dodge") +
  coord_flip() +
  scale_y_continuous(labels = label_number(big.mark = ".", decimal.mark = ",")) +
  labs(
    title = "Mastermodell: Ereignisse und ausgelöste Trigger je Event-Art",
    subtitle = "Jedes Event nutzt eine eigene KPI-basierte Triggerlogik; die Triggerwerte sind in der CSV 00_trigger_catalog_mastermodell.csv dokumentiert",
    x = "Ereignisart",
    y = "Durchschnitt pro Simulationsjahr",
    fill = "Kennzahl"
  ) +
  theme_minimal(base_size = 12)

plot_trigger_quality <- event_trigger_kpi_summary %>%
  group_by(event_label) %>%
  summarise(
    average_trigger_metric = safe_mean(average_trigger_metric_triggered),
    average_evidence_quality = safe_mean(average_evidence_quality_triggered),
    .groups = "drop"
  ) %>%
  pivot_longer(
    cols = c(average_trigger_metric, average_evidence_quality),
    names_to = "metric",
    values_to = "value"
  ) %>%
  mutate(
    metric = recode(metric,
      average_trigger_metric = "Trigger-Intensität",
      average_evidence_quality = "Nachweisqualität"
    )
  ) %>%
  ggplot(aes(x = reorder(event_label, value), y = value, fill = metric)) +
  geom_col(position = "dodge") +
  coord_flip() +
  scale_y_continuous(labels = label_percent(accuracy = 1), limits = c(0, 1)) +
  labs(
    title = "Mastermodell: Trigger-Intensität und Nachweisqualität",
    subtitle = "Auswertung nur für ausgelöste Trigger; Nachweisqualität reduziert Basis- und Manipulationsrisiko",
    x = "Ereignisart",
    y = "Durchschnittswert",
    fill = "Kennzahl"
  ) +
  theme_minimal(base_size = 12)

plot_incident_to_payout <- incident_flow_summary %>%
  pivot_longer(
    cols = c(incidents, trigger_candidates, verified_triggers, payout_cases),
    names_to = "stage",
    values_to = "count"
  ) %>%
  mutate(
    stage = factor(stage,
      levels = c("incidents", "trigger_candidates", "verified_triggers", "payout_cases"),
      labels = c("Incidents", "Trigger erfüllt", "verifizierte Trigger", "Auszahlungsfälle")
    )
  ) %>%
  ggplot(aes(x = stage, y = count, fill = stage)) +
  geom_col() +
  facet_wrap(~event_label, scales = "free_y") +
  scale_y_continuous(labels = label_number(big.mark = ".", decimal.mark = ",")) +
  labs(
    title = "Mastermodell: Vom KI-Incident zur parametrischen Auszahlung",
    subtitle = "Die Grafik zeigt, wie das Modell Incidents über Triggererfüllung, Verifikation und Auszahlung filtert",
    x = "Stufe im Prozess",
    y = "Durchschnitt pro Simulationsjahr",
    fill = "Prozessstufe"
  ) +
  theme_minimal(base_size = 12) +
  theme(axis.text.x = element_text(angle = 20, hjust = 1))

plot_basis_risk_causes <- basis_risk_cause_summary %>%
  ggplot(aes(x = reorder(event_label, cases), y = cases, fill = cause)) +
  geom_col() +
  coord_flip() +
  scale_y_continuous(labels = label_number(big.mark = ".", decimal.mark = ",")) +
  labs(
    title = "Mastermodell: Basisrisiko nach Ursache und Ereignisart",
    subtitle = "Die Aufteilung zeigt, ob Basisrisiko vor allem durch fehlende Triggererfüllung, Nachweisprobleme oder fehlende Zahlung entsteht",
    x = "Ereignisart",
    y = "Durchschnittliche Fallzahl",
    fill = "Ursache des Basisrisikos"
  ) +
  theme_minimal(base_size = 12)

plot_coverage_ratio_by_event <- coverage_ratio_by_event_summary %>%
  ggplot(aes(x = event_label, y = average_coverage_ratio_event)) +
  geom_boxplot() +
  scale_y_continuous(labels = label_percent(accuracy = 1), limits = c(0, 2)) +
  labs(
    title = "Mastermodell: Deckungsquote nach Ereignisart",
    subtitle = "Die Deckungsquote zeigt die durchschnittliche parametrische Zahlung im Verhältnis zum tatsächlichen Schaden",
    x = "Ereignisart",
    y = "Deckungsquote"
  ) +
  theme_minimal(base_size = 12) +
  theme(axis.text.x = element_text(angle = 20, hjust = 1))

plot_provider_kumul_risk <- provider_kumul_risk_summary %>%
  pivot_longer(
    cols = c(average_gross_payout, average_net_payout, p95_gross_payout, p95_net_payout),
    names_to = "metric",
    values_to = "amount"
  ) %>%
  mutate(
    metric = recode(metric,
      average_gross_payout = "Ø vor Rückversicherung",
      average_net_payout = "Ø nach Rückversicherung",
      p95_gross_payout = "P95 vor Rückversicherung",
      p95_net_payout = "P95 nach Rückversicherung"
    ),
    metric = factor(
      metric,
      levels = c(
        "Ø vor Rückversicherung",
        "Ø nach Rückversicherung",
        "P95 vor Rückversicherung",
        "P95 nach Rückversicherung"
      )
    ),
    provider_label = paste0(shock_provider, " (", percent(provider_share, accuracy = 1), " VN-Anteil)")
  ) %>%
  ggplot(aes(x = reorder(provider_label, amount), y = amount, fill = metric)) +
  geom_col(position = position_dodge(width = 0.82), width = 0.68) +
  coord_flip() +
  scale_y_continuous(labels = label_number(scale = 1e-6, suffix = " Mio. €", big.mark = ".", decimal.mark = ",")) +
  labs(
    title = "Mastermodell: Kumulrisiko nach Provider vor und nach Rückversicherung",
    subtitle = "Die Grafik zeigt durchschnittliche und extreme Provider-Kumulbelastungen jeweils vor und nach Rückversicherung",
    x = "Auslösender Provider",
    y = "Auszahlung bei systemischem Kumulereignis",
    fill = "Kennzahl"
  ) +
  theme_minimal(base_size = 12)

plot_sensitivity_analysis <- sensitivity_summary %>%
  filter(scenario != "Basisszenario") %>%
  mutate(scenario = reorder(scenario, premium_change_pct)) %>%
  ggplot(aes(x = scenario, y = premium_change_pct, fill = premium_change_pct > 0)) +
  geom_col() +
  coord_flip() +
  scale_y_continuous(labels = label_percent(accuracy = 1)) +
  labs(
    title = "Mastermodell: Sensitivitätsanalyse zentraler Modellannahmen",
    subtitle = "Gezeigt wird die Veränderung der technischen Jahresprämie je Versicherungsnehmer gegenüber dem Basisszenario",
    x = "Szenario",
    y = "Veränderung gegenüber Basisszenario",
    fill = "Prämie höher als Basis"
  ) +
  theme_minimal(base_size = 12) +
  theme(legend.position = "none")

plot_trigger_kpi_distribution <- trigger_kpi_distribution_summary %>%
  ggplot(aes(x = factor(year_id), y = kpi_value, fill = event_label)) +
  geom_col(position = "dodge") +
  geom_hline(aes(yintercept = threshold), linetype = "dashed", linewidth = 0.7) +
  facet_wrap(~kpi_name, scales = "free_y") +
  labs(
    title = "Mastermodell: Zentrale Trigger-KPIs im Vergleich zu den Schwellenwerten",
    subtitle = "Gestrichelte Linien markieren die modellierten Mindestschwellen für die Auslösung",
    x = "Modelljahr",
    y = "Durchschnittswert bei ausgelöstem Trigger",
    fill = "Ereignisart"
  ) +
  theme_minimal(base_size = 12)

plot_premium_heatmap <- premium_heatmap_summary %>%
  ggplot(aes(x = underwriting_class, y = industry, fill = average_indicated_premium)) +
  geom_tile() +
  scale_fill_continuous(labels = label_number(prefix = "€ ", big.mark = ".", decimal.mark = ",")) +
  labs(
    title = "Mastermodell: indikative Jahresprämie nach Branche und Risikoklasse",
    subtitle = "Heatmap für das erste Modelljahr auf Basis der risikogerechten Prämienverteilung",
    x = "Risikoklasse",
    y = "Branche",
    fill = "Ø Jahresprämie"
  ) +
  theme_minimal(base_size = 12)

# Schritt 12: Grafiken speichern ---------------------------------------------

ggsave(file.path(output_dir, "10_underwriting_score_mastermodell.png"), plot_risk_score, width = 11, height = 6.5, dpi = 300)
ggsave(file.path(output_dir, "11_premium_by_risk_class_mastermodell.png"), plot_premium_by_class, width = 10, height = 6, dpi = 300)
ggsave(file.path(output_dir, "12_event_payouts_mastermodell.png"), plot_event_payouts, width = 12, height = 7, dpi = 300)
ggsave(file.path(output_dir, "13_loss_distribution_mastermodell.png"), plot_loss_distribution, width = 11, height = 6.5, dpi = 300)
ggsave(file.path(output_dir, "14_reinsurance_effect_mastermodell.png"), plot_reinsurance_effect, width = 10, height = 6, dpi = 300)
ggsave(file.path(output_dir, "15_basis_risk_mastermodell.png"), plot_basis_risk, width = 12, height = 7, dpi = 300)
ggsave(file.path(output_dir, "16_coverage_ratio_mastermodell.png"), plot_coverage_ratio, width = 11, height = 6.5, dpi = 300)
ggsave(file.path(output_dir, "17_multiyear_ratios_mastermodell.png"), plot_multiyear_ratio, width = 10, height = 6, dpi = 300)
ggsave(file.path(output_dir, "18_provider_shock_mastermodell.png"), plot_provider_shock, width = 12, height = 7, dpi = 300)
ggsave(file.path(output_dir, "19_premium_decomposition_mastermodell.png"), plot_premium_decomposition, width = 11, height = 6.5, dpi = 300)
ggsave(file.path(output_dir, "21_drift_trigger_mastermodell.png"), plot_drift_trigger, width = 11, height = 6.5, dpi = 300)
ggsave(file.path(output_dir, "22_trigger_frequency_mastermodell.png"), plot_trigger_frequency, width = 12, height = 7, dpi = 300)
ggsave(file.path(output_dir, "23_trigger_quality_mastermodell.png"), plot_trigger_quality, width = 12, height = 7, dpi = 300)
ggsave(file.path(output_dir, "24_incident_to_payout_mastermodell.png"), plot_incident_to_payout, width = 13, height = 8, dpi = 300)
ggsave(file.path(output_dir, "25_basis_risk_causes_mastermodell.png"), plot_basis_risk_causes, width = 13, height = 8, dpi = 300)
ggsave(file.path(output_dir, "26_coverage_ratio_by_event_mastermodell.png"), plot_coverage_ratio_by_event, width = 12, height = 7, dpi = 300)
ggsave(file.path(output_dir, "27_provider_kumul_risk_mastermodell.png"), plot_provider_kumul_risk, width = 12, height = 7, dpi = 300)
ggsave(file.path(output_dir, "28_sensitivity_analysis_mastermodell.png"), plot_sensitivity_analysis, width = 11, height = 6.5, dpi = 300)
ggsave(file.path(output_dir, "29_trigger_kpi_distribution_mastermodell.png"), plot_trigger_kpi_distribution, width = 13, height = 8, dpi = 300)
ggsave(file.path(output_dir, "30_premium_heatmap_mastermodell.png"), plot_premium_heatmap, width = 12, height = 7, dpi = 300)

# Hinweis: Diese Version kommt vollständig ohne Zusatzpaket für Dashboard-Layouts aus.
# Es werden bewusst nur Einzelgrafiken gespeichert; keine kombinierte Dashboard-Grafik.

# Schritt 13: Konsolenausgabe für schnelle Prüfung ---------------------------

cat("\n")
cat("Modell:", modell_name, "\n")
cat("Versicherungsnehmer:", format(model_settings$n_participants, big.mark = "."), "\n")
cat("Simulationen:", format(model_settings$n_sim, big.mark = "."), "je Modelljahr\n")
cat("Modelljahre:", model_settings$n_years, "\n")
cat("Ausgabeordner:", output_dir, "\n\n")

cat("Zentrale Ergebnisse Jahr 1:\n")
print(
  premium_summary %>%
    filter(year_id == 1) %>%
    transmute(
      modell,
      expected_gross_payout = round(expected_gross_payout, 0),
      expected_net_payout = round(expected_net_payout, 0),
      technical_premium_total = round(technical_premium_total, 0),
      technical_premium_per_vn = round(technical_premium_per_vn, 0),
      expected_loss_ratio_gross = round(expected_loss_ratio_gross, 3),
      expected_combined_ratio = round(expected_combined_ratio, 3)
    )
)

cat("\nKapitalwirkung Rückversicherung Jahr 1:\n")
print(
  capital_metrics %>%
    filter(year_id == 1) %>%
    transmute(
      modell,
      var_99_gross = round(var_99_gross, 0),
      tvar_99_gross = round(tvar_99_gross, 0),
      var_99_net = round(var_99_net, 0),
      tvar_99_net = round(tvar_99_net, 0),
      capital_relief_reinsurance = round(capital_relief_reinsurance, 0)
    )
)

cat("\nFertig. Tabellen und Grafiken wurden im Ausgabeordner gespeichert.\n")
