# ==============================================================================
# 01_data_download.R
# Download kelp canopy data and environmental covariates
# ==============================================================================

source(here::here("R", "00_setup.R"))

# ==============================================================================
# 1. SBC LTER KELP CANOPY DATA
# ==============================================================================

#' Download kelp canopy data from SBC LTER
#'
#' Data package: knb-lter-sbc.74
#' Contact: Li Kui (lkui@ucsb.edu), Tom Bell (tbell@whoi.edu)
#'
#' The data contains quarterly Landsat-derived kelp canopy area estimates
#' at 30m resolution across the Southern California Bight (1984-present)

download_sbc_kelp <- function(dest_dir = paths$data_raw) {

  # SBC LTER data portal - kelp canopy package
  # NOTE: Check https://sbclter.msi.ucsb.edu/data/catalog/package/?package=knb-lter-sbc.74
  # for the most current data version and download links

  kelp_url <- "https://sbclter.msi.ucsb.edu/external/Reef/Data/Kelp_Biomass/kelp_quarterly_biomass.csv"

  dest_file <- file.path(dest_dir, "kelp_quarterly_biomass.csv")

  message("Downloading SBC LTER kelp canopy data...")
  message("Source: knb-lter-sbc.74")

  # TODO: Replace with actual EDI/SBC LTER API call

  # This may require authentication or use of the EDI data package API
  # Contact Li Kui for access if download fails

  tryCatch({
    download.file(kelp_url, dest_file, mode = "wb")
    message("Downloaded to: ", dest_file)
  }, error = function(e) {
    message("Download failed. Please manually download from:")
    message("https://sbclter.msi.ucsb.edu/data/catalog/package/?package=knb-lter-sbc.74")
    message("And place the file in: ", dest_dir)
  })

  return(dest_file)
}

# ==============================================================================
# 2. PATCH DELINEATION SHAPEFILE
# ==============================================================================

#' Download/obtain kelp patch delineation shapefile
#'
#' Patch definitions following Kavanaugh et al. (2014) and Castorani et al. (2015)
#' Contact Tom Bell for current best practices and updated shapefiles

download_patch_shapefile <- function(dest_dir = paths$data_raw) {

  # NOTE: Patch shapefiles may not be publicly available
  # Contact Tom Bell (tbell@whoi.edu) for access

  message("Patch delineation shapefile:")
  message("  - Contact Tom Bell (tbell@whoi.edu) for current shapefile")
  message("  - Should follow Kavanaugh et al. (2014) methodology")
  message("  - Place shapefile in: ", file.path(dest_dir, "patches/"))

  # Create placeholder directory
  dir.create(file.path(dest_dir, "patches"), showWarnings = FALSE)

  return(file.path(dest_dir, "patches"))
}

# ==============================================================================
# 3. SEA SURFACE TEMPERATURE
# ==============================================================================

#' Download SST data from NOAA OISST or MODIS
#'
#' Options:
#'   - NOAA OISST: Daily, 0.25 degree resolution (1982-present)
#'   - MODIS Aqua: Daily, 4km resolution (2002-present)
#'
#' We'll compute: monthly means, anomalies, MHW metrics
#'
#' NOTE: As of Dec 2025, OISST data has been pre-downloaded via ERDDAP to:
#'   data/raw/sst/
#'   - oisst_1984_1992.nc
#'   - oisst_1993_2001.nc
#'   - oisst_2002_2010.nc
#'   - oisst_2011_2019.nc
#'   - oisst_2020_2025.nc
#' Source: https://coastwatch.pfeg.noaa.gov/erddap/griddap/ncdcOisst21Agg_LonPM180.html

download_sst <- function(dest_dir = paths$data_raw,
                         source = c("oisst", "modis"),
                         year_start = config$year_start,
                         year_end = config$year_end) {

  source <- match.arg(source)
  sst_dir <- file.path(dest_dir, "sst")
  dir.create(sst_dir, showWarnings = FALSE)

  message("SST data download")
  message("  Source: ", source)
  message("  Years: ", year_start, "-", year_end)

  if (source == "oisst") {
    # NOAA OISST v2.1 - download in 9-year chunks via ERDDAP
    # ERDDAP limit: max 9 consecutive years per request

    base_url <- "https://coastwatch.pfeg.noaa.gov/erddap/griddap/ncdcOisst21Agg_LonPM180.nc"

    # Define year chunks
    chunks <- list(
      c(1984, 1992),
      c(1993, 2001),
      c(2002, 2010),
      c(2011, 2019),
      c(2020, 2025)
    )

    for (chunk in chunks) {
      y_start <- chunk[1]
      y_end <- chunk[2]

      if (y_start > year_end || y_end < year_start) next

      filename <- sprintf("oisst_%d_%d.nc", y_start, y_end)
      dest_file <- file.path(sst_dir, filename)

      if (file.exists(dest_file)) {
        message("  ", filename, " already exists")
        next
      }

      # Build ERDDAP query URL
      # Format: sst[(time_start):(time_end)][(zlev)][(lat_start):(lat_end)][(lon_start):(lon_end)]
      erddap_url <- sprintf(
        "%s?sst[(%d-01-01T12:00:00Z):1:(%d-12-31T12:00:00Z)][(0.0):1:(0.0)][(%.1f):1:(%.1f)][(%.2f):1:(%.2f)]",
        base_url, y_start, y_end,
        config$bbox["ymin"], config$bbox["ymax"],
        config$bbox["xmin"], config$bbox["xmax"]
      )

      message("  Downloading ", filename, "...")
      tryCatch({
        # Use curl with -g flag to disable glob patterns
        system2("curl", args = c("-g", "-s", "-o", dest_file, shQuote(erddap_url)))
        message("    Downloaded: ", filename)
      }, error = function(e) {
        message("    Download failed for ", filename)
      })
    }

  } else if (source == "modis") {
    message("MODIS SST available via NASA OceanColor or ERDDAP")
    message("Higher resolution but shorter time series (2002+)")
  }

  return(sst_dir)
}

#' Load and combine OISST NetCDF files into a tidy dataframe
#'
#' @param sst_dir Directory containing OISST NetCDF files
#' @return A tibble with columns: date, year, month, lat, lon, sst

load_sst_data <- function(sst_dir = file.path(paths$data_raw, "sst")) {

  library(ncdf4)
  library(tidync)

  nc_files <- list.files(sst_dir, pattern = "oisst.*\\.nc$", full.names = TRUE)

  if (length(nc_files) == 0) {
    stop("No OISST NetCDF files found in ", sst_dir)
  }

  message("Loading SST from ", length(nc_files), " NetCDF files...")

  sst_list <- lapply(nc_files, function(f) {
    message("  Reading: ", basename(f))

    # Use tidync for cleaner extraction
    nc <- tidync(f)

    # Extract SST data
    sst_df <- nc %>%
      hyper_tibble() %>%
      mutate(
        date = as.POSIXct(time, origin = "1970-01-01", tz = "UTC"),
        year = lubridate::year(date),
        month = lubridate::month(date),
        quarter = lubridate::quarter(date),
        lat = latitude,
        lon = longitude
      ) %>%
      select(date, year, month, quarter, lat, lon, sst) %>%
      filter(!is.na(sst), sst > -3)  # Remove fill values

    return(sst_df)
  })

  sst_all <- bind_rows(sst_list) %>%
    arrange(date, lat, lon)

  message("Loaded SST data: ", nrow(sst_all), " observations")
  message("  Date range: ", min(sst_all$date), " to ", max(sst_all$date))
  message("  Lat range: ", min(sst_all$lat), " to ", max(sst_all$lat))
  message("  Lon range: ", min(sst_all$lon), " to ", max(sst_all$lon))

  return(sst_all)
}

#' Compute monthly SST summaries for each grid cell
#'
#' @param sst_data Daily SST data from load_sst_data()
#' @return Monthly SST means, anomalies, and extremes

compute_monthly_sst <- function(sst_data) {

  # Compute monthly means
  monthly_sst <- sst_data %>%
    group_by(year, month, lat, lon) %>%
    summarize(
      sst_mean = mean(sst, na.rm = TRUE),
      sst_max = max(sst, na.rm = TRUE),
      sst_min = min(sst, na.rm = TRUE),
      n_days = n(),
      .groups = "drop"
    )

  # Compute climatology (1984-2010 baseline)
  climatology <- sst_data %>%
    filter(year >= 1984, year <= 2010) %>%
    group_by(month, lat, lon) %>%
    summarize(
      sst_clim = mean(sst, na.rm = TRUE),
      sst_sd = sd(sst, na.rm = TRUE),
      .groups = "drop"
    )

  # Add anomalies
  monthly_sst <- monthly_sst %>%
    left_join(climatology, by = c("month", "lat", "lon")) %>%
    mutate(
      sst_anom = sst_mean - sst_clim,
      sst_anom_std = sst_anom / sst_sd  # Standardized anomaly
    )

  message("Computed monthly SST summaries: ", nrow(monthly_sst), " month-location combinations")

  return(monthly_sst)
}

#' Compute Marine Heatwave (MHW) metrics following Hobday et al. (2016)
#'
#' @param sst_data Daily SST data from load_sst_data()
#' @param threshold_percentile Percentile for MHW threshold (default 90)
#' @return MHW metrics per quarter

compute_mhw_metrics <- function(sst_data, threshold_percentile = 90) {

  # Compute daily climatology and threshold (1984-2010 baseline)
  # Using day-of-year with 11-day smoothing window

  baseline <- sst_data %>%
    filter(year >= 1984, year <= 2010) %>%
    mutate(doy = lubridate::yday(date)) %>%
    group_by(doy, lat, lon) %>%
    summarize(
      sst_clim_daily = mean(sst, na.rm = TRUE),
      sst_thresh = quantile(sst, threshold_percentile/100, na.rm = TRUE),
      .groups = "drop"
    )

  # Apply smoothing to climatology and threshold
  baseline <- baseline %>%
    group_by(lat, lon) %>%
    arrange(doy) %>%
    mutate(
      sst_clim_smooth = zoo::rollmean(sst_clim_daily, k = 11, fill = NA, align = "center"),
      sst_thresh_smooth = zoo::rollmean(sst_thresh, k = 11, fill = NA, align = "center")
    ) %>%
    ungroup()

  # Join with daily data and identify MHW days
  sst_mhw <- sst_data %>%
    mutate(doy = lubridate::yday(date)) %>%
    left_join(
      baseline %>% select(doy, lat, lon, sst_clim_smooth, sst_thresh_smooth),
      by = c("doy", "lat", "lon")
    ) %>%
    mutate(
      is_mhw = sst > sst_thresh_smooth,
      mhw_intensity = ifelse(is_mhw, sst - sst_thresh_smooth, 0)
    )

  # Aggregate to quarterly MHW metrics
  quarterly_mhw <- sst_mhw %>%
    group_by(year, quarter, lat, lon) %>%
    summarize(
      mhw_days = sum(is_mhw, na.rm = TRUE),
      mhw_intensity_mean = mean(mhw_intensity[is_mhw], na.rm = TRUE),
      mhw_intensity_max = max(mhw_intensity, na.rm = TRUE),
      mhw_cum_intensity = sum(mhw_intensity, na.rm = TRUE),
      .groups = "drop"
    ) %>%
    mutate(
      mhw_intensity_mean = ifelse(is.nan(mhw_intensity_mean), 0, mhw_intensity_mean),
      mhw_intensity_max = ifelse(is.infinite(mhw_intensity_max), 0, mhw_intensity_max)
    )

  message("Computed quarterly MHW metrics: ", nrow(quarterly_mhw), " quarter-location combinations")

  return(quarterly_mhw)
}

# ==============================================================================
# 4. WAVE HEIGHT DATA
# ==============================================================================

#' Download wave height data
#'
#' Sources:
#'   - CDIP buoys: High quality point data
#'   - WaveWatch III: Gridded hindcast (1979-present)

download_waves <- function(dest_dir = paths$data_raw) {

  message("Wave data options:")

  # CDIP (Coastal Data Information Program)
  message("\n1. CDIP Buoys (cdip.ucsd.edu)")
  message("   Key buoys for study region:")
  message("   - 073: La Jolla")
  message("   - 093: San Pedro")
  message("   - 107: Pt. Loma South")
  message("   - 191: Harvest")
  message("   - 155: Santa Cruz Basin")

  # WaveWatch III
  message("\n2. WaveWatch III Hindcast")
  message("   Available via: https://polar.ncep.noaa.gov/waves/")
  message("   Or THREDDS: https://www.ncei.noaa.gov/thredds/")

  # Variables of interest
  message("\nVariables to extract:")
  message("   - Significant wave height (Hs)")
  message("   - Peak period (Tp)")
  message("   - Mean direction")
  message("   - Compute: monthly max, seasonal exposure index")

  return(file.path(dest_dir, "waves/"))
}

# ==============================================================================
# 5. CLIMATE INDICES
# ==============================================================================

#' Download climate index time series (ENSO, NPGO, PDO)
#'
#' NOTE: As of Dec 2025, these files have been pre-downloaded to:
#'   data/raw/climate_indices/
#'   - mei_v2.data (MEI v2, 1979-2025)
#'   - npgo.txt (NPGO, 1950-Sep 2025)
#'   - oni.txt (ONI, 1950-present)
#'   - pdo.dat (PDO, 1854-present)

download_climate_indices <- function(dest_dir = paths$data_raw, force = FALSE) {

  indices_dir <- file.path(dest_dir, "climate_indices")
  dir.create(indices_dir, showWarnings = FALSE)

  # --- ENSO (Multivariate ENSO Index v2) ---
  mei_file <- file.path(indices_dir, "mei_v2.data")
  if (!file.exists(mei_file) || force) {
    mei_url <- "https://psl.noaa.gov/enso/mei/data/meiv2.data"
    message("Downloading MEI v2 (ENSO)...")
    tryCatch({
      download.file(mei_url, mei_file, mode = "wb", quiet = TRUE)
      message("  Downloaded MEI v2")
    }, error = function(e) {
      message("  MEI download failed. Get manually from: https://psl.noaa.gov/enso/mei/")
    })
  } else {
    message("MEI v2 already exists: ", mei_file)
  }

  # --- ONI (Oceanic Nino Index) ---
  oni_file <- file.path(indices_dir, "oni.txt")
  if (!file.exists(oni_file) || force) {
    oni_url <- "https://www.cpc.ncep.noaa.gov/data/indices/oni.ascii.txt"
    message("Downloading ONI...")
    tryCatch({
      download.file(oni_url, oni_file, mode = "wb", quiet = TRUE)
      message("  Downloaded ONI")
    }, error = function(e) {
      message("  ONI download failed")
    })
  } else {
    message("ONI already exists: ", oni_file)
  }

  # --- NPGO (North Pacific Gyre Oscillation) ---
  npgo_file <- file.path(indices_dir, "npgo.txt")
  if (!file.exists(npgo_file) || force) {
    npgo_url <- "https://www.o3d.org/npgo/data/NPGO.txt"
    message("Downloading NPGO...")
    tryCatch({
      download.file(npgo_url, npgo_file, mode = "wb", quiet = TRUE)
      message("  Downloaded NPGO")
    }, error = function(e) {
      message("  NPGO download failed. Get manually from: http://www.o3d.org/npgo/")
    })
  } else {
    message("NPGO already exists: ", npgo_file)
  }

  # --- PDO (Pacific Decadal Oscillation) ---
  pdo_file <- file.path(indices_dir, "pdo.dat")
  if (!file.exists(pdo_file) || force) {
    pdo_url <- "https://www.ncei.noaa.gov/pub/data/cmb/ersst/v5/index/ersst.v5.pdo.dat"
    message("Downloading PDO...")
    tryCatch({
      download.file(pdo_url, pdo_file, mode = "wb", quiet = TRUE)
      message("  Downloaded PDO")
    }, error = function(e) {
      message("  PDO download failed")
    })
  } else {
    message("PDO already exists: ", pdo_file)
  }

  return(indices_dir)
}

#' Load and process climate indices into a tidy format
#'
#' @return A tibble with columns: year, month, mei, npgo, oni, pdo

load_climate_indices <- function(indices_dir = file.path(paths$data_raw, "climate_indices")) {

  # Load MEI v2 (format: year, then 12 monthly values)
  mei_raw <- read.table(
    file.path(indices_dir, "mei_v2.data"),
    skip = 1, header = FALSE, fill = TRUE
  )
  mei <- mei_raw %>%
    filter(!is.na(V1) & V1 >= 1979 & V1 <= 2100) %>%
    select(year = V1, V2:V13) %>%
    pivot_longer(cols = V2:V13, names_to = "month_col", values_to = "mei") %>%
    mutate(month = as.integer(gsub("V", "", month_col)) - 1) %>%
    select(year, month, mei) %>%
    filter(!is.na(mei))

  # Load NPGO (format: year, month, value)
  npgo_raw <- read.table(
    file.path(indices_dir, "npgo.txt"),
    comment.char = "#", header = FALSE
  )
  npgo <- npgo_raw %>%
    rename(year = V1, month = V2, npgo = V3) %>%
    mutate(year = as.integer(year), month = as.integer(month))

  # Load ONI (format: SEAS YR TOTAL ANOM)
  oni_raw <- read.table(
    file.path(indices_dir, "oni.txt"),
    header = TRUE, fill = TRUE
  )
  # ONI uses 3-month seasons (DJF, JFM, etc.) - assign to middle month
  season_to_month <- c(
    DJF = 1, JFM = 2, FMA = 3, MAM = 4, AMJ = 5, MJJ = 6,
    JJA = 7, JAS = 8, ASO = 9, SON = 10, OND = 11, NDJ = 12
  )
  oni <- oni_raw %>%
    mutate(month = season_to_month[SEAS]) %>%
    rename(year = YR, oni = ANOM) %>%
    select(year, month, oni)

  # Load PDO (format: year, then 12 monthly values)
  pdo_raw <- read.table(
    file.path(indices_dir, "pdo.dat"),
    skip = 2, header = FALSE, fill = TRUE
  )
  pdo <- pdo_raw %>%
    filter(!is.na(V1) & V1 >= 1854 & V1 <= 2100) %>%
    select(year = V1, V2:V13) %>%
    pivot_longer(cols = V2:V13, names_to = "month_col", values_to = "pdo") %>%
    mutate(month = as.integer(gsub("V", "", month_col)) - 1) %>%
    select(year, month, pdo) %>%
    filter(!is.na(pdo))

  # Join all indices
  climate_indices <- mei %>%
    full_join(npgo, by = c("year", "month")) %>%
    full_join(oni, by = c("year", "month")) %>%
    full_join(pdo, by = c("year", "month")) %>%
    arrange(year, month) %>%
    filter(year >= 1984, year <= 2025)  # Focus on study period

  message("Loaded climate indices: ", nrow(climate_indices), " monthly observations")
  message("  Years: ", min(climate_indices$year), "-", max(climate_indices$year))

  return(climate_indices)
}

# ==============================================================================
# 6. CMIP6 PROJECTIONS (for climate scenarios)
# ==============================================================================

#' Document CMIP6 data sources for future projections

get_cmip6_info <- function() {

  message("CMIP6 SST projections for climate scenarios (Phase 5 of project)")
  message("\nRecommended scenarios:")
  message("  - SSP1-2.6 (low emissions)")
  message("  - SSP2-4.5 (intermediate)")
  message("  - SSP5-8.5 (high emissions)")

  message("\nData access:")
  message("  - ESGF: https://esgf-node.llnl.gov/search/cmip6/")
  message("  - Downscaled projections may be available for California")
  message("  - Contact Eric Ward for Owen Liu paper methodology")

  message("\nVariables needed:")
  message("  - tos (sea surface temperature)")
  message("  - Potentially wave/wind projections")
}

# ==============================================================================
# MAIN EXECUTION
# ==============================================================================

if (sys.nframe() == 0) {

  message("="
  ,"
" |> rep(70) |> paste(collapse=""))
  message("KELP METAPOPULATION DATA DOWNLOAD")
  message("=", rep("=", 70) |> paste(collapse=""))

  # 1. Kelp canopy data
  message("\n[1/5] Kelp canopy data")
  download_sbc_kelp()

  # 2. Patch shapefile
  message("\n[2/5] Patch delineation")
  download_patch_shapefile()

  # 3. SST
  message("\n[3/5] Sea surface temperature")
  download_sst()

  # 4. Waves
  message("\n[4/5] Wave height")
  download_waves()

  # 5. Climate indices
  message("\n[5/5] Climate indices")
  download_climate_indices()

  message("\n", rep("=", 70) |> paste(collapse=""))
  message("Data download complete. Check messages above for any manual steps required.")
}
