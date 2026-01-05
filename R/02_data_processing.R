# ==============================================================================
# 02_data_processing.R
# Clean, merge, and format data for analysis
# ==============================================================================

source(here::here("R", "00_setup.R"))

# Additional packages for NetCDF handling
library(ncdf4)
library(tidync)

# ==============================================================================
# 1. LOAD RAW DATA FROM NETCDF
# ==============================================================================

#' Load kelp canopy data from SBC LTER NetCDF file
#'
#' Data source: knb-lter-sbc.74
#' File: LandsatKelpBiomass_2025_Q3_withmetadata.nc
#'
#' Structure:
#'   - 594,190 stations (30m Landsat pixels)
#'   - 167 time steps (quarterly, 1984-2025)
#'   - Variables: biomass, area (with standard errors)

load_kelp_netcdf <- function(file_path = file.path(paths$data_raw,
                                                    "LandsatKelpBiomass_2025_Q3_withmetadata.nc")) {

  message("Loading SBC LTER kelp NetCDF data...")
  message("  File: ", basename(file_path))

  # Open NetCDF connection
  nc <- nc_open(file_path)

  # Extract dimensions
  n_stations <- nc$dim$station$len
  n_times <- nc$dim$time$len

  message("  Stations: ", format(n_stations, big.mark = ","))
  message("  Time steps: ", n_times)

  # Extract coordinate variables
  lat <- ncvar_get(nc, "latitude")
  lon <- ncvar_get(nc, "longitude")
  year <- ncvar_get(nc, "year")
  quarter <- ncvar_get(nc, "quarter")
  time_days <- ncvar_get(nc, "time")

  message("  Time range: ", min(year), " Q", min(quarter[year == min(year)]),
          " to ", max(year), " Q", max(quarter[year == max(year)]))

  # Extract kelp data (this is a large matrix: time x station)
  # Using chunks to manage memory if needed
  message("  Loading biomass data...")
  biomass <- ncvar_get(nc, "biomass")  # time x station matrix

  message("  Loading area data...")
  area <- ncvar_get(nc, "area")  # time x station matrix

  nc_close(nc)

  # Convert to long format tibble
  message("  Converting to long format (this may take a moment)...")

  # Create time index tibble
  time_df <- tibble(
    time_idx = seq_along(year),
    year = year,
    quarter = quarter
  )

  # Create station index tibble with coordinates
  station_df <- tibble(
    station_id = seq_along(lat),
    lat = lat,
    lon = lon
  )

  # Convert matrices to long format
  # biomass and area are [time, station] matrices
  # Fill value is -1, convert to NA

  kelp_long <- expand_grid(
    time_idx = seq_len(n_times),
    station_id = seq_len(n_stations)
  ) |>
    mutate(
      biomass = as.vector(t(biomass)),  # Transpose to get correct order
      area = as.vector(t(area))
    ) |>
    # Replace fill values with NA
    mutate(
      biomass = if_else(biomass == -1, NA_integer_, biomass),
      area = if_else(area == -1, NA_integer_, area)
    ) |>
    # Join time and station info
    left_join(time_df, by = "time_idx") |>
    left_join(station_df, by = "station_id")

  message("  Raw data: ", format(nrow(kelp_long), big.mark = ","), " pixel-quarter observations")

  return(kelp_long)
}

#' Filter to study region and non-zero observations
#'
#' The full dataset is very large. For initial analysis, we can:
#'   1. Filter to Southern California Bight
#'   2. Remove pixels that are always zero (never had kelp)

filter_kelp_data <- function(kelp_data,
                             bbox = config$bbox,
                             min_observations = 10) {

  message("Filtering kelp data to study region...")

  # Filter to bounding box
  kelp_filtered <- kelp_data |>
    filter(
      lon >= bbox["xmin"], lon <= bbox["xmax"],
      lat >= bbox["ymin"], lat <= bbox["ymax"]
    )

  message("  After bbox filter: ", format(nrow(kelp_filtered), big.mark = ","), " obs")

  # Identify pixels that ever had kelp
  pixels_with_kelp <- kelp_filtered |>
    group_by(station_id) |>
    summarize(
      ever_present = any(area > 0 | biomass > 0, na.rm = TRUE),
      n_present = sum(area > 0 | biomass > 0, na.rm = TRUE),
      .groups = "drop"
    ) |>
    filter(ever_present, n_present >= min_observations)

  message("  Pixels with kelp (>= ", min_observations, " obs): ",
          format(nrow(pixels_with_kelp), big.mark = ","))

  # Keep only pixels with kelp history
  kelp_final <- kelp_filtered |>
    semi_join(pixels_with_kelp, by = "station_id") |>
    # Remove rows with all NA
    filter(!is.na(area) | !is.na(biomass))

  message("  Final observations: ", format(nrow(kelp_final), big.mark = ","))

  return(kelp_final)
}

#' Quick summary of kelp data

summarize_kelp_data <- function(kelp_data) {

  message("\n=== KELP DATA SUMMARY ===\n")

  # Temporal coverage
  temporal <- kelp_data |>
    distinct(year, quarter) |>
    arrange(year, quarter)

  message("Time range: ", min(temporal$year), "-", max(temporal$year))
  message("Quarters: ", nrow(temporal))

  # Spatial coverage
  spatial <- kelp_data |>
    distinct(station_id, lat, lon)

  message("Unique pixels: ", format(nrow(spatial), big.mark = ","))
  message("Lat range: ", round(min(spatial$lat), 2), " to ", round(max(spatial$lat), 2))
  message("Lon range: ", round(min(spatial$lon), 2), " to ", round(max(spatial$lon), 2))

  # Kelp statistics
  message("\nKelp biomass (kg/900m^2):")
  message("  Min: ", min(kelp_data$biomass, na.rm = TRUE))
  message("  Median: ", median(kelp_data$biomass, na.rm = TRUE))
  message("  Mean: ", round(mean(kelp_data$biomass, na.rm = TRUE), 1))
  message("  Max: ", max(kelp_data$biomass, na.rm = TRUE))

  message("\nKelp area (m^2/900m^2):")
  message("  Min: ", min(kelp_data$area, na.rm = TRUE))
  message("  Median: ", median(kelp_data$area, na.rm = TRUE))
  message("  Mean: ", round(mean(kelp_data$area, na.rm = TRUE), 1))
  message("  Max: ", max(kelp_data$area, na.rm = TRUE))

  # Zero/presence statistics
  n_zero <- sum(kelp_data$area == 0, na.rm = TRUE)
  n_total <- sum(!is.na(kelp_data$area))
  pct_zero <- n_zero / n_total * 100

  message("\nZero observations: ", format(n_zero, big.mark = ","),
          " (", round(pct_zero, 1), "%)")

  return(invisible(NULL))
}

#' Load patch definitions from Cavanaugh et al. (2014)
#'
#' Data source: knb-lter-sbc.101.2
#' Patches were delineated using spatial synchrony-based clustering
#' to avoid the "mega-patch" problem
#'
#' Returns a tibble with patch_id assigned to each pixel location

load_patch_definitions <- function(
    central_ca_file = file.path(paths$data_raw,
                                 "knb-lter-sbc.101.2",
                                 "cavanaugh_etal_mpyrifera_patch_defs_centralCA_20160926.csv"),
    southern_ca_file = file.path(paths$data_raw,
                                  "knb-lter-sbc.101.2",
                                  "cavanaugh_etal_mpyrifera_patch_defs_southernCA_20160926.csv")) {

  message("Loading patch definitions (Cavanaugh et al. 2014)...")

  patches <- list()

  # Load Central California patches
  if (file.exists(central_ca_file)) {
    patches$central <- read_csv(central_ca_file, show_col_types = FALSE) |>
      rename(
        patch_id = patch_number,
        lat = pixel_latitude,
        lon = pixel_longitude
      ) |>
      mutate(region = "central_ca")

    message("  Central CA: ", format(nrow(patches$central), big.mark = ","), " pixels, ",
            n_distinct(patches$central$patch_id), " patches")
  } else {
    message("  Central CA file not found")
  }

  # Load Southern California patches
  if (file.exists(southern_ca_file)) {
    patches$southern <- read_csv(southern_ca_file, show_col_types = FALSE) |>
      rename(
        patch_id = patch_number,
        lat = pixel_latitude,
        lon = pixel_longitude
      ) |>
      mutate(region = "southern_ca")

    message("  Southern CA: ", format(nrow(patches$southern), big.mark = ","), " pixels, ",
            n_distinct(patches$southern$patch_id), " patches")
  } else {
    message("  Southern CA file not found")
  }

  # Combine
  all_patches <- bind_rows(patches)

  message("  Total: ", format(nrow(all_patches), big.mark = ","), " pixels, ",
          n_distinct(all_patches$patch_id), " patches")

  return(all_patches)
}

#' Join kelp data to patch definitions
#'
#' Matches kelp pixel data to patch IDs based on coordinates
#' Uses a small tolerance for coordinate matching

join_kelp_to_patches <- function(kelp_data, patch_defs, coord_tolerance = 0.0001) {

 message("Joining kelp data to patch definitions...")

  # Round coordinates to handle floating point precision
  kelp_rounded <- kelp_data |>
    mutate(
      lat_round = round(lat, 5),
      lon_round = round(lon, 5)
    )

  patch_rounded <- patch_defs |>
    mutate(
      lat_round = round(lat, 5),
      lon_round = round(lon, 5)
    ) |>
    select(patch_id, region, lat_round, lon_round)

  # Join by rounded coordinates
  kelp_with_patches <- kelp_rounded |>
    left_join(patch_rounded, by = c("lat_round", "lon_round")) |>
    select(-lat_round, -lon_round)

  # Report match rate
  n_matched <- sum(!is.na(kelp_with_patches$patch_id))
  n_total <- nrow(kelp_with_patches)
  pct_matched <- n_matched / n_total * 100

  message("  Matched: ", format(n_matched, big.mark = ","), " / ",
          format(n_total, big.mark = ","), " (", round(pct_matched, 1), "%)")
  message("  Unique patches: ", n_distinct(kelp_with_patches$patch_id, na.rm = TRUE))

  return(kelp_with_patches)
}

#' Aggregate kelp data to patch level
#'
#' Sum biomass/area across all pixels within each patch for each time step

aggregate_to_patches <- function(kelp_data) {

  message("Aggregating kelp data to patch level...")

  # Filter to pixels with patch assignments
  kelp_in_patches <- kelp_data |>
    filter(!is.na(patch_id))

  # Aggregate by patch and time
  kelp_aggregated <- kelp_in_patches |>
    group_by(patch_id, region, year, quarter) |>
    summarize(
      kelp_biomass = sum(kelp_biomass, na.rm = TRUE),
      kelp_area = sum(kelp_area, na.rm = TRUE),
      n_pixels = n(),
      n_pixels_with_kelp = sum(kelp_area > 0 | kelp_biomass > 0, na.rm = TRUE),
      # Centroid coordinates for sdmTMB
      lat = mean(lat, na.rm = TRUE),
      lon = mean(lon, na.rm = TRUE),
      .groups = "drop"
    )

  message("  ", n_distinct(kelp_aggregated$patch_id), " patches")
  message("  ", nrow(kelp_aggregated), " patch-time observations")

  return(kelp_aggregated)
}

#' Load Tom Bell's pre-aggregated patch biomass data
#'
#' This is a convenience dataset where Tom Bell has already:
#' - Matched pixels to patches (Cavanaugh et al. 2014 definitions)
#' - Excluded patches < 25 pixels
#' - Summed biomass by patch and quarter
#' - Flagged NaN fractions
#'
#' NOTE: This data goes through ~Q4 2022. For analyses through 2025,
#' either request an update from Tom or re-aggregate from the NetCDF.

load_tom_bell_patch_data <- function(
    file_path = file.path(paths$data_raw,
                           "knb-lter-sbc.101.2",
                           "Adrian_Patch.xlsx"),
    nan_threshold = 0.25) {

  message("Loading Tom Bell pre-aggregated patch data...")
  message("  File: ", basename(file_path))

  if (!file.exists(file_path)) {
    stop("File not found: ", file_path)
  }

  # Requires readxl package
  if (!requireNamespace("readxl", quietly = TRUE)) {
    stop("Package 'readxl' required. Install with: install.packages('readxl')")
  }

  # Load sheets
  biomass_raw <- readxl::read_excel(file_path, sheet = "Biomass")
  nan_frac <- readxl::read_excel(file_path, sheet = "%NaN")
  time_index <- readxl::read_excel(file_path, sheet = "Year_Quarter")

  message("  Sheets loaded: Biomass, %NaN, Year_Quarter")

  # Get patch IDs (first column is typically patch names)
  # Structure: rows = patches, columns = time steps
  patch_ids <- biomass_raw[[1]]
  biomass_matrix <- as.matrix(biomass_raw[, -1])
  nan_matrix <- as.matrix(nan_frac[, -1])

  # Get time info
  n_times <- ncol(biomass_matrix)

  # Convert to long format
  kelp_long <- tibble(
    patch_id = rep(patch_ids, times = n_times),
    time_idx = rep(seq_len(n_times), each = length(patch_ids)),
    kelp_biomass = as.vector(biomass_matrix),
    nan_fraction = as.vector(nan_matrix)
  )

  # Add year/quarter from time index if available
  if (nrow(time_index) == n_times) {
    time_df <- time_index |>
      mutate(time_idx = row_number())
    kelp_long <- kelp_long |>
      left_join(time_df, by = "time_idx")
  }

  # Apply NaN threshold
  kelp_filtered <- kelp_long |>
    mutate(
      kelp_biomass = if_else(nan_fraction > nan_threshold, NA_real_, kelp_biomass)
    )

  n_filtered <- sum(kelp_long$nan_fraction > nan_threshold, na.rm = TRUE)
  message("  Applied NaN threshold: ", nan_threshold * 100, "%")
  message("  Observations set to NA: ", format(n_filtered, big.mark = ","))

  # Summary
  message("  Patches: ", n_distinct(kelp_filtered$patch_id))
  message("  Time steps: ", n_times)
  message("  Total observations: ", format(nrow(kelp_filtered), big.mark = ","))

  # Note about data coverage
  message("\n  NOTE: This file covers through ~Q4 2022")
  message("  For 2023-2025 data, re-aggregate from NetCDF or request update from Tom Bell")

  return(kelp_filtered)
}

# ==============================================================================
# 2. PROCESS ENVIRONMENTAL COVARIATES
# ==============================================================================

#' Process SST data: compute monthly means, anomalies, MHW metrics

process_sst <- function(sst_raw_dir = file.path(paths$data_raw, "sst")) {

  message("Processing SST data...")

  # TODO: Load SST NetCDF files
  # This will depend on the actual data format (OISST vs MODIS)

  # Example processing workflow:
  # 1. Load daily SST rasters
  # 2. Extract values at kelp patch locations
  # 3. Compute:
  #    - Monthly mean SST
  #    - Monthly max SST
  #    - Monthly anomaly (relative to climatology)
  #    - Cumulative degree-days above threshold (e.g., 20°C)
  #    - Marine heatwave metrics (following Hobday et al. 2016)

  # Placeholder structure for SST data
  sst_processed <- tibble(
    patch_id = integer(),
    year = integer(),
    month = integer(),
    sst_mean = numeric(),
    sst_max = numeric(),
    sst_anomaly = numeric(),
    mhw_days = integer(),
    mhw_intensity = numeric(),
    degree_days_above_20 = numeric()
  )

  return(sst_processed)
}

#' Process wave data

process_waves <- function(wave_raw_dir = file.path(paths$data_raw, "waves")) {

  message("Processing wave data...")

  # Compute wave exposure metrics:
  # - Monthly mean significant wave height (Hs)
  # - Monthly max Hs
  # - Seasonal wave exposure (winter storms)
  # - Wave energy flux

  wave_processed <- tibble(
    patch_id = integer(),
    year = integer(),
    month = integer(),
    wave_hs_mean = numeric(),
    wave_hs_max = numeric(),
    wave_energy = numeric()
  )

  return(wave_processed)
}

#' Load and format climate indices

process_climate_indices <- function(indices_dir = file.path(paths$data_raw, "climate_indices")) {

  message("Processing climate indices...")

  # --- MEI/ENSO ---
  mei <- read_table(file.path(indices_dir, "mei_v2.txt"),
                    skip = 1, col_names = FALSE) |>
    # Format depends on actual file structure
    pivot_longer(-1, names_to = "month", values_to = "mei") |>
    rename(year = 1) |>
    mutate(month = as.integer(str_extract(month, "\\d+")))

  # --- NPGO ---
  # npgo <- read_table(file.path(indices_dir, "npgo.txt"), ...)

  # --- PDO ---
  # pdo <- read_table(file.path(indices_dir, "pdo.txt"), ...)

  # Combine indices
  climate_indices <- mei  # |> left_join(npgo) |> left_join(pdo)

  return(climate_indices)
}

# ==============================================================================
# 3. MERGE ALL DATA
# ==============================================================================

#' Create analysis-ready dataset

create_analysis_dataset <- function(kelp_data, sst_data, wave_data, climate_indices) {

  message("Creating merged analysis dataset...")

  # Join kelp with environmental data
  analysis_data <- kelp_data |>

    # Add monthly environmental data (assign quarter to middle month)
    mutate(month = case_when(
      quarter == 1 ~ 2,
      quarter == 2 ~ 5,
      quarter == 3 ~ 8,
      quarter == 4 ~ 11
    )) |>

    # Join SST
    left_join(sst_data, by = c("patch_id", "year", "month")) |>

    # Join waves
    left_join(wave_data, by = c("patch_id", "year", "month")) |>

    # Join climate indices
    left_join(climate_indices, by = c("year", "month")) |>

    # Create lagged variables for stress memory analysis
    group_by(patch_id) |>
    arrange(year, quarter) |>
    mutate(
      # Lagged kelp (for growth rate calculation)
      kelp_lag1 = lag(kelp_area, 1),
      kelp_lag2 = lag(kelp_area, 2),

      # Lagged SST (for stress memory)
      sst_lag1 = lag(sst_mean, 1),
      sst_lag2 = lag(sst_mean, 2),
      sst_lag4 = lag(sst_mean, 4),  # 1 year lag

      # Cumulative thermal exposure (rolling sum)
      sst_cum_4q = zoo::rollsum(sst_anomaly, k = 4, fill = NA, align = "right")
    ) |>
    ungroup()

  # Add spatial coordinates for sdmTMB
  # (will need patch centroid coordinates)

  message("  Final dataset: ", nrow(analysis_data), " observations")
  message("  ", n_distinct(analysis_data$patch_id), " patches")
  message("  ", n_distinct(analysis_data$year), " years")

  return(analysis_data)
}

# ==============================================================================
# 4. PREPARE SPATIAL DATA FOR sdmTMB
# ==============================================================================

#' Add UTM coordinates and create mesh for sdmTMB

prepare_spatial <- function(analysis_data, patches_sf) {

  message("Preparing spatial data for sdmTMB...")

  # Get patch centroids
  patch_coords <- patches_sf |>
    st_centroid() |>
    st_transform(config$crs_projected) |>  # UTM Zone 11N
    mutate(
      X = st_coordinates(geometry)[, 1] / 1000,  # km
      Y = st_coordinates(geometry)[, 2] / 1000   # km
    ) |>
    st_drop_geometry() |>
    select(patch_id, X, Y)

  # Add coordinates to analysis data
  analysis_data <- analysis_data |>
    left_join(patch_coords, by = "patch_id")

  # Create sdmTMB mesh
  mesh <- make_mesh(
    analysis_data,
    xy_cols = c("X", "Y"),
    cutoff = config$mesh_cutoff  # minimum triangle edge in km
  )

  message("  Mesh created with ", mesh$mesh$n, " vertices")

  return(list(data = analysis_data, mesh = mesh))
}

# ==============================================================================
# 5. DATA QUALITY CHECKS
# ==============================================================================

#' Run data quality diagnostics

check_data_quality <- function(analysis_data) {

  message("\n=== DATA QUALITY REPORT ===\n")

  # Missing data summary
  missing <- analysis_data |>
    summarize(across(everything(), ~sum(is.na(.)))) |>
    pivot_longer(everything(), names_to = "variable", values_to = "n_missing") |>
    filter(n_missing > 0) |>
    mutate(pct_missing = n_missing / nrow(analysis_data) * 100)

  message("Missing data:")
  print(missing)

  # Temporal coverage by patch
  coverage <- analysis_data |>
    group_by(patch_id) |>
    summarize(
      n_obs = n(),
      year_min = min(year),
      year_max = max(year),
      n_years = n_distinct(year)
    )

  message("\nTemporal coverage:")
  message("  Observations per patch: ", round(mean(coverage$n_obs), 1),
          " (range: ", min(coverage$n_obs), "-", max(coverage$n_obs), ")")

  # Check for zeros (important for distribution choice)
  n_zeros <- sum(analysis_data$kelp_area == 0, na.rm = TRUE)
  pct_zeros <- n_zeros / nrow(analysis_data) * 100

  message("\nZero observations: ", n_zeros, " (", round(pct_zeros, 1), "%)")
  message("  -> Consider Tweedie or delta model if zeros are common")

  # Check kelp distribution
  message("\nKelp area distribution:")
  message("  Min: ", round(min(analysis_data$kelp_area, na.rm = TRUE), 2))
  message("  Median: ", round(median(analysis_data$kelp_area, na.rm = TRUE), 2))
  message("  Max: ", round(max(analysis_data$kelp_area, na.rm = TRUE), 2))

  return(invisible(NULL))
}

# ==============================================================================
# MAIN EXECUTION
# ==============================================================================

if (sys.nframe() == 0) {

  message(strrep("=", 70))
  message("DATA PROCESSING")
  message(strrep("=", 70))

  # ===========================================================================
  # TWO PATHWAYS FOR DATA PREPARATION
  # ===========================================================================
  #
  # PATHWAY A: Tom Bell's pre-aggregated patch data (quick start)
  #   - File: Adrian_Patch.xlsx
  #   - Already aggregated to patches (Cavanaugh et al. 2014)
  #   - Covers through ~Q4 2022
  #   - Good for initial exploratory analysis
  #
  # PATHWAY B: From-scratch aggregation from NetCDF (full control)
  #   - File: LandsatKelpBiomass_2025_Q3_withmetadata.nc
  #   - Full pixel-level data through Q3 2025
  #   - Join to patch definitions yourself
  #   - Required for analyses using 2023-2025 data
  #
  # ===========================================================================

  # ---------------------------------------------------------------------------
  # PATHWAY A: Load Tom Bell's pre-aggregated data
  # ---------------------------------------------------------------------------

  tom_patch_file <- file.path(paths$data_raw, "knb-lter-sbc.101.2", "Adrian_Patch.xlsx")

  if (file.exists(tom_patch_file)) {
    message("\n=== PATHWAY A: Loading Tom Bell pre-aggregated patch data ===\n")

    kelp_patches_tom <- load_tom_bell_patch_data(tom_patch_file, nan_threshold = 0.25)

    # Save for quick modeling
    saveRDS(kelp_patches_tom, file.path(paths$data_processed, "kelp_patch_tom_bell.rds"))
    message("\n  Saved to: ", file.path(paths$data_processed, "kelp_patch_tom_bell.rds"))
  }

  # ---------------------------------------------------------------------------
  # PATHWAY B: Full processing from NetCDF
  # ---------------------------------------------------------------------------

  kelp_nc_file <- file.path(paths$data_raw, "LandsatKelpBiomass_2025_Q3_withmetadata.nc")

  if (file.exists(kelp_nc_file)) {
    message("\n=== PATHWAY B: Processing from NetCDF (full 1984-2025 data) ===\n")

    # Step 1: Load NetCDF
    message("[1/7] Loading kelp NetCDF data...")
    kelp_raw <- load_kelp_netcdf(kelp_nc_file)

    # Step 2: Filter to study region
    message("\n[2/7] Filtering to study region...")
    kelp_filtered <- filter_kelp_data(kelp_raw, bbox = config$bbox)

    # Step 3: Summarize
    message("\n[3/7] Data summary:")
    summarize_kelp_data(kelp_filtered)

    # Step 4: Load patch definitions
    message("\n[4/7] Loading patch definitions (Cavanaugh et al. 2014)...")
    patch_defs <- load_patch_definitions()

    # Step 5: Join kelp data to patches
    message("\n[5/7] Joining kelp pixels to patches...")
    kelp_with_patches <- join_kelp_to_patches(kelp_filtered, patch_defs)

    # Step 6: Aggregate to patch level
    message("\n[6/7] Aggregating to patch level...")
    kelp_patches <- aggregate_to_patches(kelp_with_patches)

    # Add UTM coordinates for sdmTMB
    kelp_patches <- kelp_patches |>
      st_as_sf(coords = c("lon", "lat"), crs = config$crs_geographic) |>
      st_transform(config$crs_projected) |>
      mutate(
        X = st_coordinates(geometry)[, 1] / 1000,  # km
        Y = st_coordinates(geometry)[, 2] / 1000   # km
      ) |>
      st_drop_geometry()

    # Step 7: Save
    message("\n[7/7] Saving processed data...")
    saveRDS(kelp_patches, file.path(paths$data_processed, "kelp_patch_data.rds"))
    write_csv(kelp_patches, file.path(paths$data_processed, "kelp_patch_data.csv"))
    message("  Saved to: ", paths$data_processed)

    # Also save pixel-level data if needed later
    # saveRDS(kelp_with_patches, file.path(paths$data_processed, "kelp_pixel_with_patches.rds"))

    message("\n", strrep("=", 70))
    message("DATA PROCESSING COMPLETE")
    message(strrep("=", 70))

  } else {
    message("\nNetCDF file not found: ", kelp_nc_file)
    message("Download from: https://sbclter.msi.ucsb.edu/data/catalog/package/?package=knb-lter-sbc.74")
  }

  # ---------------------------------------------------------------------------
  # SUMMARY: Available processed data files
  # ---------------------------------------------------------------------------
  message("\n=== PROCESSED DATA FILES ===")
  message("1. kelp_patch_tom_bell.rds  - Tom's pre-aggregated (through ~2022)")
  message("2. kelp_patch_data.rds      - Full re-aggregation (through 2025)")
  message("3. kelp_patch_data.csv      - CSV version of #2")
  message("\nFor sdmTMB modeling, use the .rds files (faster loading)")
}
