# ==============================================================================
# 05_models_tier2.R
# Tier 2: Spatiotemporal models with AR1 and random walk fields
# ==============================================================================

source(here::here("R", "00_setup.R"))

# ==============================================================================
# 1. SPATIOTEMPORAL MODEL SPECIFICATION
# ==============================================================================

#' Fit Tier 2 model with spatiotemporal random field
#'
#' Model structure:
#'   log(kelp)_t = intercept + β·X_t + ω(s) + ε(s,t)
#'
#' Where:
#'   - ω(s) = persistent spatial random field
#'   - ε(s,t) = spatiotemporal field with temporal autocorrelation
#'
#' Spatiotemporal field options:
#'   - AR1: ε(s,t) = ρ·ε(s,t-1) + innovation
#'   - RW (IID): Independent fields each time step
#'   - RW: Random walk in time

fit_tier2_ar1 <- function(data, mesh,
                          family = tweedie(),
                          include_spatial = TRUE) {

  message("Fitting Tier 2 model with AR1 spatiotemporal field...")

  # Ensure time variable is properly formatted
  data <- data |>
    arrange(year, quarter) |>
    mutate(time_id = as.integer(as.factor(paste(year, quarter, sep = "_"))))

  formula <- kelp_area ~ sst_mean + wave_hs_mean + mei + npgo

  fit <- sdmTMB(
    formula = formula,
    data = data,
    mesh = mesh,
    family = family,
    time = "time_id",
    spatial = if (include_spatial) "on" else "off",
    spatiotemporal = "ar1",  # AR1 autocorrelation in spatiotemporal field
    silent = FALSE
  )

  # Extract AR1 coefficient
  ar1_coef <- tidy(fit, effects = "ran_pars") |>
    filter(term == "rho")

  message("  AR1 coefficient (ρ): ", round(ar1_coef$estimate, 3))
  message("  ρ > 0: Positive temporal autocorrelation (persistence)")
  message("  ρ < 0: Negative autocorrelation (potential hydra effect)")

  return(fit)
}

#' Fit model with IID (independent) spatiotemporal fields

fit_tier2_iid <- function(data, mesh, family = tweedie()) {

  message("Fitting Tier 2 model with IID spatiotemporal fields...")

  data <- data |>
    mutate(time_id = as.integer(as.factor(paste(year, quarter, sep = "_"))))

  formula <- kelp_area ~ sst_mean + wave_hs_mean + mei + npgo

  fit <- sdmTMB(
    formula = formula,
    data = data,
    mesh = mesh,
    family = family,
    time = "time_id",
    spatial = "on",
    spatiotemporal = "iid",  # Independent fields each time
    silent = FALSE
  )

  return(fit)
}

#' Fit model with random walk spatiotemporal field

fit_tier2_rw <- function(data, mesh, family = tweedie()) {

  message("Fitting Tier 2 model with random walk spatiotemporal field...")

  data <- data |>
    mutate(time_id = as.integer(as.factor(paste(year, quarter, sep = "_"))))

  formula <- kelp_area ~ sst_mean + wave_hs_mean + mei + npgo

  fit <- sdmTMB(
    formula = formula,
    data = data,
    mesh = mesh,
    family = family,
    time = "time_id",
    spatial = "on",
    spatiotemporal = "rw",  # Random walk
    silent = FALSE
  )

  return(fit)
}

# ==============================================================================
# 2. COMPARE SPATIOTEMPORAL STRUCTURES
# ==============================================================================

#' Compare different spatiotemporal field structures

compare_spatiotemporal <- function(data, mesh, family = tweedie()) {

  message("Comparing spatiotemporal field structures...")

  data <- data |>
    mutate(time_id = as.integer(as.factor(paste(year, quarter, sep = "_"))))

  formula <- kelp_area ~ sst_mean + wave_hs_mean + mei + npgo

  structures <- c("off", "iid", "ar1", "rw")
  results <- list()

  for (st in structures) {
    message("  Fitting: spatiotemporal = ", st)

    tryCatch({
      fit <- sdmTMB(
        formula = formula,
        data = data,
        mesh = mesh,
        family = family,
        time = if (st == "off") NULL else "time_id",
        spatial = "on",
        spatiotemporal = st,
        silent = TRUE
      )

      results[[st]] <- list(
        model = fit,
        aic = AIC(fit),
        converged = fit$model$convergence == 0
      )

      message("    AIC: ", round(AIC(fit), 1))

    }, error = function(e) {
      message("    FAILED: ", e$message)
      results[[st]] <- list(model = NULL, aic = NA, converged = FALSE)
    })
  }

  # Comparison table
  comparison <- tibble(
    spatiotemporal = names(results),
    AIC = sapply(results, function(x) x$aic),
    converged = sapply(results, function(x) x$converged)
  ) |>
    mutate(deltaAIC = AIC - min(AIC, na.rm = TRUE)) |>
    arrange(AIC)

  message("\nSpatiotemporal structure comparison:")
  print(comparison)

  return(results)
}

# ==============================================================================
# 3. EXTRACT AND VISUALIZE SPATIOTEMPORAL FIELD
# ==============================================================================

#' Visualize spatiotemporal field over time

plot_spatiotemporal_field <- function(fit, data, time_steps = NULL) {

  message("Extracting spatiotemporal field...")

  # Get unique time steps
  time_lookup <- data |>
    distinct(time_id, year, quarter) |>
    arrange(time_id)

  if (is.null(time_steps)) {
    # Select representative time steps (e.g., every 8th = every 2 years)
    time_steps <- time_lookup$time_id[seq(1, nrow(time_lookup), by = 8)]
  }

  # Prediction grid
  pred_grid <- expand.grid(
    X = seq(min(data$X), max(data$X), length.out = 50),
    Y = seq(min(data$Y), max(data$Y), length.out = 50)
  )

  # Add mean covariates
  pred_grid$sst_mean <- mean(data$sst_mean, na.rm = TRUE)
  pred_grid$wave_hs_mean <- mean(data$wave_hs_mean, na.rm = TRUE)
  pred_grid$mei <- 0
  pred_grid$npgo <- 0

  # Predict for each time step
  all_preds <- list()

  for (t in time_steps) {
    pred_t <- pred_grid
    pred_t$time_id <- t

    preds <- predict(fit, newdata = pred_t)
    pred_t$epsilon_st <- preds$epsilon_st

    # Add time labels
    time_info <- time_lookup |> filter(time_id == t)
    pred_t$time_label <- paste(time_info$year, "Q", time_info$quarter, sep = "")

    all_preds[[as.character(t)]] <- pred_t
  }

  plot_data <- bind_rows(all_preds)

  # Faceted plot
  p <- ggplot(plot_data, aes(x = X, y = Y, fill = epsilon_st)) +
    geom_raster() +
    facet_wrap(~time_label, ncol = 4) +
    scale_fill_gradient2(
      low = "brown", mid = "white", high = "darkgreen",
      midpoint = 0,
      name = "Spatiotemporal\nField"
    ) +
    labs(
      title = "Spatiotemporal Random Field Over Time",
      x = "Easting (km)",
      y = "Northing (km)"
    ) +
    coord_fixed() +
    theme_minimal() +
    theme(
      strip.text = element_text(size = 8),
      axis.text = element_text(size = 7)
    )

  return(p)
}

#' Plot temporal evolution at specific locations

plot_temporal_field_evolution <- function(fit, data, n_locations = 5) {

  # Select representative locations
  selected_locs <- data |>
    distinct(patch_id, X, Y) |>
    slice_sample(n = n_locations)

  # Get predictions at these locations over time
  time_lookup <- data |>
    distinct(time_id, year, quarter) |>
    arrange(time_id)

  pred_data <- expand.grid(
    loc_idx = seq_len(nrow(selected_locs)),
    time_id = time_lookup$time_id
  ) |>
    mutate(
      X = selected_locs$X[loc_idx],
      Y = selected_locs$Y[loc_idx],
      patch_id = selected_locs$patch_id[loc_idx],
      sst_mean = mean(data$sst_mean, na.rm = TRUE),
      wave_hs_mean = mean(data$wave_hs_mean, na.rm = TRUE),
      mei = 0,
      npgo = 0
    ) |>
    left_join(time_lookup, by = "time_id")

  preds <- predict(fit, newdata = pred_data)
  pred_data$epsilon_st <- preds$epsilon_st

  # Create date for plotting
  pred_data <- pred_data |>
    mutate(date = ymd(paste(year, quarter * 3, "15", sep = "-")))

  p <- ggplot(pred_data, aes(x = date, y = epsilon_st, color = as.factor(patch_id))) +
    geom_line() +
    geom_hline(yintercept = 0, linetype = "dashed", color = "gray") +
    labs(
      title = "Spatiotemporal Field Evolution at Selected Patches",
      x = NULL,
      y = "Spatiotemporal Field Value",
      color = "Patch"
    ) +
    theme_minimal() +
    theme(legend.position = "bottom")

  return(p)
}

# ==============================================================================
# 4. AR1 INTERPRETATION AND HYDRA EFFECT TEST
# ==============================================================================

#' Interpret AR1 coefficient in context of hydra effect hypothesis

interpret_ar1 <- function(fit) {

  message("\n=== AR1 COEFFICIENT INTERPRETATION ===\n")

  # Extract AR1 coefficient with confidence interval
  ar1_params <- tidy(fit, effects = "ran_pars", conf.int = TRUE) |>
    filter(term == "rho")

  if (nrow(ar1_params) == 0) {
    message("No AR1 coefficient found. Model may not have AR1 structure.")
    return(NULL)
  }

  rho <- ar1_params$estimate
  rho_lo <- ar1_params$conf.low
  rho_hi <- ar1_params$conf.high

  message(sprintf("AR1 coefficient (ρ): %.3f (95%% CI: %.3f to %.3f)",
                  rho, rho_lo, rho_hi))

  message("\nInterpretation:")

  if (rho > 0.5) {
    message("  STRONG POSITIVE: High persistence in spatiotemporal deviations")
    message("  - Good years tend to follow good years")
    message("  - Suggests stable source-sink structure")
  } else if (rho > 0) {
    message("  WEAK POSITIVE: Modest temporal persistence")
    message("  - Some carryover of conditions between quarters")
  } else if (rho > -0.3) {
    message("  WEAK NEGATIVE: Potential hydra effect signature")
    message("  - Local extinction may promote subsequent recovery")
    message("  - Warrants further investigation with occupancy model")
  } else {
    message("  STRONG NEGATIVE: Evidence for hydra effect")
    message("  - Disturbance-mediated mortality appears to benefit persistence")
    message("  - Consistent with Boettiger et al. (2018) hypothesis")
  }

  message("\nNote: This is based on continuous kelp area.")
  message("For formal hydra test, use occupancy (presence/absence) model.")

  return(ar1_params)
}

# ==============================================================================
# 5. MODEL VALIDATION
# ==============================================================================

#' Leave-future-out cross-validation for temporal models

loo_cv_temporal <- function(data, mesh, family = tweedie(), n_holdout = 8) {

  message("Leave-future-out cross-validation...")
  message("  Holding out last ", n_holdout, " time steps")

  data <- data |>
    mutate(time_id = as.integer(as.factor(paste(year, quarter, sep = "_"))))

  max_time <- max(data$time_id)
  cutoff <- max_time - n_holdout

  # Training data
  train <- data |> filter(time_id <= cutoff)

  # Test data
  test <- data |> filter(time_id > cutoff)

  message("  Training: ", nrow(train), " obs, Test: ", nrow(test), " obs")

  # Fit on training
  formula <- kelp_area ~ sst_mean + wave_hs_mean + mei + npgo

  fit <- sdmTMB(
    formula = formula,
    data = train,
    mesh = mesh,
    family = family,
    time = "time_id",
    spatial = "on",
    spatiotemporal = "ar1",
    silent = TRUE
  )

  # Predict on test
  # Note: For future predictions, need to handle the time structure carefully
  preds <- predict(fit, newdata = test, type = "response")

  # Calculate performance metrics
  test$predicted <- preds$est

  rmse <- sqrt(mean((test$kelp_area - test$predicted)^2, na.rm = TRUE))
  mae <- mean(abs(test$kelp_area - test$predicted), na.rm = TRUE)
  cor_obs_pred <- cor(test$kelp_area, test$predicted, use = "complete.obs")

  message("\nValidation metrics:")
  message("  RMSE: ", round(rmse, 2))
  message("  MAE: ", round(mae, 2))
  message("  Correlation: ", round(cor_obs_pred, 3))

  return(list(
    fit = fit,
    predictions = test,
    metrics = tibble(rmse = rmse, mae = mae, correlation = cor_obs_pred)
  ))
}

# ==============================================================================
# MAIN EXECUTION
# ==============================================================================

if (sys.nframe() == 0) {

  message("="
, rep("=", 70) |> paste(collapse=""))
  message("TIER 2 MODELS: SPATIOTEMPORAL DYNAMICS")
  message("=", rep("=", 70) |> paste(collapse=""))

  # Load data
  # analysis_data <- read_csv(file.path(paths$data_processed, "kelp_analysis_data.csv"))
  # mesh <- readRDS(file.path(paths$data_processed, "sdmtmb_mesh.rds"))

  # --- 1. Compare spatiotemporal structures ---
  # st_comparison <- compare_spatiotemporal(analysis_data, mesh)

  # --- 2. Fit best model (likely AR1) ---
  # tier2_fit <- fit_tier2_ar1(analysis_data, mesh)

  # --- 3. Interpret AR1 coefficient ---
  # ar1_interpretation <- interpret_ar1(tier2_fit)

  # --- 4. Visualize spatiotemporal field ---
  # st_field_map <- plot_spatiotemporal_field(tier2_fit, analysis_data)
  # st_field_time <- plot_temporal_field_evolution(tier2_fit, analysis_data)

  # --- 5. Cross-validation ---
  # cv_results <- loo_cv_temporal(analysis_data, mesh)

  # --- 6. Save results ---
  # saveRDS(tier2_fit, file.path(paths$output_models, "tier2_ar1.rds"))
  # ggsave(file.path(paths$output_figures, "tier2_spatiotemporal_field.png"),
  #        st_field_map, width = 12, height = 10)

  message("\nTier 2 template created. Uncomment code after data is ready.")
}
