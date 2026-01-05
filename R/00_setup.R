# ==============================================================================
# 00_setup.R
# Project setup: packages, paths, and configuration
# ==============================================================================

# --- Package Installation -----------------------------------------------------

required_packages <- c(

  # Core modeling
  "sdmTMB",
  "TMB",

  # Data manipulation
  "tidyverse",
  "lubridate",
  "here",

  # Spatial
  "sf",
  "terra",
  "raster",

  # NetCDF handling
  "ncdf4",
  "tidync",

  # Visualization
  "ggplot2",
  "patchwork",
  "viridis",
  "scales",

  # Model diagnostics
  "DHARMa",

  # Data access
  "httr",
  "xml2",
  "jsonlite",
  "readxl"
)

# Install missing packages
install_if_missing <- function(pkg) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    message(paste("Installing:", pkg))
    install.packages(pkg)
  }
}

invisible(lapply(required_packages, install_if_missing))

# Load core packages
library(tidyverse)
library(sf)
library(sdmTMB)
library(here)

# --- Project Paths ------------------------------------------------------------

paths <- list(
  data_raw       = here("data", "raw"),
  data_processed = here("data", "processed"),
  data_metadata  = here("data", "metadata"),
  output_figures = here("output", "figures"),
  output_tables  = here("output", "tables"),
  output_models  = here("output", "models"),
  functions      = here("R", "functions")
)

# Create directories if they don't exist
walk(paths, ~dir.create(.x, recursive = TRUE, showWarnings = FALSE))

# --- Configuration ------------------------------------------------------------

config <- list(
  # SBC LTER kelp data package
  sbc_kelp_package = "knb-lter-sbc.74",
  sbc_base_url = "https://sbclter.msi.ucsb.edu/",

  # Study region bounds (Southern California Bight)
  bbox = c(xmin = -120.7, xmax = -117.0, ymin = 32.5, ymax = 34.5),

  # Temporal range
  year_start = 1984,
  year_end = 2024,

  # sdmTMB mesh settings
  mesh_cutoff = 10,  # km, minimum triangle edge length

  # Projection CRS (UTM Zone 11N for Southern California)
  crs_projected = 32611,
  crs_geographic = 4326
)

# --- Helper Functions ---------------------------------------------------------

# Source all functions in the functions directory
function_files <- list.files(paths$functions, pattern = "\\.R$", full.names = TRUE)
walk(function_files, source)

# Print setup confirmation
message("Setup complete. Project root: ", here())
message("sdmTMB version: ", packageVersion("sdmTMB"))
