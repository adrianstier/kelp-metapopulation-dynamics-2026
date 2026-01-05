# ==============================================================================
# 04_models_tier1.R
# Tier 1: Baseline spatial models with fixed effects
# ==============================================================================

source(here::here("R", "00_setup.R"))

# ==============================================================================
# 1. MODEL SPECIFICATION
# ==============================================================================

#' Fit Tier 1 baseline spatial model
#'
#' Model structure:
#'   log(kelp) = intercept + β₁·SST + β₂·waves + β₃·ENSO + β₄·NPGO + ω(s) + ε
#'
#' Where:
#'   - ω(s) = spatial random field (Matérn GP)
#'   - ε = observation error
#'
#' This captures persistent spatial structure in kelp abundance
#' after accounting for environmental covariates

fit_tier1_model <- function(data, mesh,
                            family = tweedie(),
                            formula = NULL) {

  message("Fitting Tier 1 baseline spatial model...")
  message("  Family: ", family$family)

  # Default formula if not specified
  if (is.null(formula)) {
    formula <- kelp_area ~ sst_mean + wave_hs_mean + mei + npgo
  }

  # Fit model with spatial random field
  fit <- sdmTMB(
    formula = formula,
    data = data,
    mesh = mesh,
    family = family,
    spatial = "on",           # Include spatial random field
    spatiotemporal = "off",   # No spatiotemporal field yet (Tier 2)
    time = NULL,              # Cross-sectional model pooled across time
    silent = FALSE
  )

  message("  Model fit complete")
  print(fit)

  return(fit)
}

# ==============================================================================
# 2. ALTERNATIVE OBSERVATION MODELS
# ==============================================================================

#' Compare different observation model families
#'
#' Kelp canopy data is positive continuous with zeros.
#' Options:
#'   - Tweedie: handles zeros and continuous positive values
#'   - Delta-lognormal: explicit zero/positive process
#'   - Gamma (if few zeros): positive continuous only

compare_families <- function(data, mesh, formula) {

  message("Comparing observation model families...")

  families <- list(
    tweedie = tweedie(link = "log"),
    delta_lognormal = delta_lognormal(),
    delta_gamma = delta_gamma()
  )

  results <- list()

  for (fam_name in names(families)) {
    message("  Fitting: ", fam_name)

    tryCatch({
      fit <- sdmTMB(
        formula = formula,
        data = data,
        mesh = mesh,
        family = families[[fam_name]],
        spatial = "on",
        spatiotemporal = "off"
      )

      results[[fam_name]] <- list(
        model = fit,
        aic = AIC(fit),
        converged = fit$model$convergence == 0
      )

      message("    AIC: ", round(AIC(fit), 1))

    }, error = function(e) {
      message("    FAILED: ", e$message)
      results[[fam_name]] <- list(model = NULL, aic = NA, converged = FALSE)
    })
  }

  # Summary table
  comparison <- tibble(
    family = names(results),
    AIC = sapply(results, function(x) x$aic),
    converged = sapply(results, function(x) x$converged)
  ) |>
    arrange(AIC)

  message("\nFamily comparison:")
  print(comparison)

  return(results)
}

# ==============================================================================
# 3. TIME-POOLED VS. BY-YEAR MODELS
# ==============================================================================

#' Fit model with year as factor (time-varying intercepts)

fit_tier1_with_year <- function(data, mesh, family = tweedie()) {

  message("Fitting Tier 1 model with year effects...")

  # Year as factor for time-varying intercepts
  data <- data |>
    mutate(year_factor = as.factor(year))

  formula <- kelp_area ~ 0 + year_factor + sst_mean + wave_hs_mean + mei + npgo

  fit <- sdmTMB(
    formula = formula,
    data = data,
    mesh = mesh,
    family = family,
    spatial = "on",
    spatiotemporal = "off"
  )

  return(fit)
}

# ==============================================================================
# 4. MODEL DIAGNOSTICS
# ==============================================================================

#' Run comprehensive model diagnostics

diagnose_model <- function(fit, data) {

  message("Running model diagnostics...")

  # --- Convergence ---
  message("\n1. Convergence check:")
  message("   Convergence code: ", fit$model$convergence)
  message("   Max gradient: ", max(abs(fit$gradients)))

  if (fit$model$convergence != 0) {
    warning("Model did not converge! Consider simplifying or adjusting.")
  }

  # --- Residuals ---
  message("\n2. Residual diagnostics:")

  # Get randomized quantile residuals
  data$resid <- residuals(fit, type = "mle-mvn")

  # QQ plot
  p_qq <- ggplot(data, aes(sample = resid)) +
    stat_qq() +
    stat_qq_line(color = "red") +
    labs(title = "QQ Plot of Residuals") +
    theme_minimal()

  # Residuals vs fitted
  data$fitted <- predict(fit)$est

  p_resid_fitted <- ggplot(data, aes(x = fitted, y = resid)) +
    geom_point(alpha = 0.3) +
    geom_hline(yintercept = 0, color = "red", linetype = "dashed") +
    geom_smooth(method = "loess", se = FALSE, color = "blue") +
    labs(
      title = "Residuals vs Fitted",
      x = "Fitted Values",
      y = "Residuals"
    ) +
    theme_minimal()

  # Spatial residuals
  p_spatial_resid <- ggplot(data, aes(x = X, y = Y, color = resid)) +
    geom_point(size = 1) +
    scale_color_gradient2(low = "blue", mid = "white", high = "red", midpoint = 0) +
    labs(
      title = "Spatial Distribution of Residuals",
      color = "Residual"
    ) +
    coord_fixed() +
    theme_minimal()

  # --- DHARMa diagnostics ---
  message("\n3. DHARMa diagnostics:")
  sim_resid <- DHARMa::simulateResiduals(fit)
  DHARMa::plotSimulatedResiduals(sim_resid)

  # Combine diagnostic plots
  diagnostic_plots <- list(
    qq = p_qq,
    resid_fitted = p_resid_fitted,
    spatial_resid = p_spatial_resid
  )

  return(diagnostic_plots)
}

# ==============================================================================
# 5. EXTRACT SPATIAL RANDOM FIELD
# ==============================================================================

#' Extract and visualize the spatial random field

extract_spatial_field <- function(fit, data, mesh) {

  message("Extracting spatial random field...")

  # Predict on a grid for visualization
  # Create prediction grid covering study area
  pred_grid <- expand.grid(
    X = seq(min(data$X), max(data$X), length.out = 100),
    Y = seq(min(data$Y), max(data$Y), length.out = 100)
  )

  # Add mean covariate values for prediction
  pred_grid$sst_mean <- mean(data$sst_mean, na.rm = TRUE)
  pred_grid$wave_hs_mean <- mean(data$wave_hs_mean, na.rm = TRUE)
  pred_grid$mei <- 0
  pred_grid$npgo <- 0

  # Predict spatial field only
  predictions <- predict(fit, newdata = pred_grid)

  # Extract spatial random effect
  pred_grid$omega <- predictions$omega_s

  # Plot spatial field
  p <- ggplot(pred_grid, aes(x = X, y = Y, fill = omega)) +
    geom_raster() +
    scale_fill_gradient2(
      low = "brown", mid = "white", high = "darkgreen",
      midpoint = 0,
      name = "Spatial\nRandom Field"
    ) +
    labs(
      title = "Estimated Spatial Random Field",
      subtitle = "Persistent spatial structure in kelp abundance",
      x = "Easting (km)",
      y = "Northing (km)"
    ) +
    coord_fixed() +
    theme_minimal()

  return(list(predictions = pred_grid, plot = p))
}

# ==============================================================================
# 6. COEFFICIENT INTERPRETATION
# ==============================================================================

#' Summarize and interpret model coefficients

interpret_coefficients <- function(fit) {

  message("\nModel coefficient interpretation:")

  # Extract fixed effects
  coefs <- tidy(fit, effects = "fixed", conf.int = TRUE)

  print(coefs)

  message("\nInterpretation (on log scale):")

  for (i in seq_len(nrow(coefs))) {
    term <- coefs$term[i]
    est <- coefs$estimate[i]

    if (term != "(Intercept)") {
      pct_change <- (exp(est) - 1) * 100
      message(sprintf("  %s: %.1f%% change in kelp per unit increase",
                      term, pct_change))
    }
  }

  # Spatial variance
  spatial_var <- tidy(fit, effects = "ran_pars") |>
    filter(term == "sigma_O")

  if (nrow(spatial_var) > 0) {
    message(sprintf("\nSpatial field SD: %.2f", spatial_var$estimate))
    message("  (larger values = more unexplained spatial structure)")
  }

  return(coefs)
}

# ==============================================================================
# 7. MODEL SELECTION
# ==============================================================================

#' Compare models with different covariate sets

compare_covariate_models <- function(data, mesh, family = tweedie()) {

  message("Comparing covariate models...")

  formulas <- list(
    null = kelp_area ~ 1,
    sst_only = kelp_area ~ sst_mean,
    waves_only = kelp_area ~ wave_hs_mean,
    climate_only = kelp_area ~ mei + npgo,
    local = kelp_area ~ sst_mean + wave_hs_mean,
    full = kelp_area ~ sst_mean + wave_hs_mean + mei + npgo
  )

  results <- list()

  for (model_name in names(formulas)) {
    message("  Fitting: ", model_name)

    fit <- sdmTMB(
      formula = formulas[[model_name]],
      data = data,
      mesh = mesh,
      family = family,
      spatial = "on",
      spatiotemporal = "off"
    )

    results[[model_name]] <- fit
  }

  # AIC comparison
  aic_table <- tibble(
    model = names(results),
    AIC = sapply(results, AIC),
    n_params = sapply(results, function(x) length(x$model$par))
  ) |>
    mutate(deltaAIC = AIC - min(AIC)) |>
    arrange(AIC)

  message("\nModel comparison (AIC):")
  print(aic_table)

  return(list(models = results, comparison = aic_table))
}

# ==============================================================================
# MAIN EXECUTION
# ==============================================================================

if (sys.nframe() == 0) {

  message("="
, rep("=", 70) |> paste(collapse=""))
  message("TIER 1 MODELS: BASELINE SPATIAL")
  message("=", rep("=", 70) |> paste(collapse=""))

  # Load data
  # analysis_data <- read_csv(file.path(paths$data_processed, "kelp_analysis_data.csv"))
  # mesh <- readRDS(file.path(paths$data_processed, "sdmtmb_mesh.rds"))

  # --- 1. Compare observation model families ---
  # formula <- kelp_area ~ sst_mean + wave_hs_mean + mei + npgo
  # family_comparison <- compare_families(analysis_data, mesh, formula)

  # --- 2. Fit best model ---
  # tier1_fit <- fit_tier1_model(analysis_data, mesh, family = tweedie())

  # --- 3. Diagnostics ---
  # diagnostics <- diagnose_model(tier1_fit, analysis_data)

  # --- 4. Extract spatial field ---
  # spatial_field <- extract_spatial_field(tier1_fit, analysis_data, mesh)

  # --- 5. Interpret coefficients ---
  # coefs <- interpret_coefficients(tier1_fit)

  # --- 6. Compare covariate models ---
  # model_comparison <- compare_covariate_models(analysis_data, mesh)

  # --- 7. Save results ---
  # saveRDS(tier1_fit, file.path(paths$output_models, "tier1_baseline.rds"))
  # ggsave(file.path(paths$output_figures, "tier1_spatial_field.png"),
  #        spatial_field$plot, width = 10, height = 8)

  message("\nTier 1 template created. Uncomment code after data is ready.")
}
