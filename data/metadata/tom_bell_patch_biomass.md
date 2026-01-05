# Tom Bell Pre-Aggregated Patch Biomass Data

## Source

**From:** Tom W Bell III (tbell@whoi.edu)
**To:** Adrian Stier
**Date:** January 18, 2023
**Subject:** Patch biomass data

## File

**Filename:** `Adrian_Patch.xlsx`

**Location:** `data/raw/knb-lter-sbc.101.2/`

## Description

Pre-aggregated kelp biomass summed by patch, based on the Cavanaugh et al. (2014) patch definitions applied to the SBC LTER Landsat kelp biomass time series.

## Sheets

| Sheet | Description |
|-------|-------------|
| `Biomass` | Patch-level kelp biomass (kg wet weight) per quarter |
| `%NaN` | Fraction (0-1) of pixels that were NaN for each patch at each quarter |
| `Year_Quarter` | Time index mapping |

## Processing Notes (from Tom Bell)

1. **Excluded small patches**: Patches < 25 pixels were removed

2. **NaN handling**:
   - Tom set kelp data to NaN if 100% of pixels were NaN for a quarter
   - User should decide their own NaN threshold (Tom usually uses 25%)

3. **Known issues (as of Jan 2023)**:
   - High NaN rates (>25%) for small patches on west side of Catalina Island
   - Likely due to seasonal waves obscuring kelp pixels
   - Dataset was scheduled for reprocessing before Q1 2023 update to fix masking issues around Catalina and Santa Cruz islands

## Update Required

**Current data coverage:** Through ~Q4 2022 (needs verification)

**Action needed:** Request updated aggregation from Tom Bell to extend through Q3 2025 to match the current Landsat kelp biomass NetCDF file.

## Usage

This file provides a convenient starting point for patch-level analysis without needing to:
1. Load the full 99 million observation pixel-level NetCDF
2. Match pixels to patch definitions
3. Aggregate biomass by patch and quarter

However, for full control over NaN thresholds and to include the latest data, consider re-aggregating from the raw NetCDF using the processing script.

## Related Files

- **Kelp biomass source:** `LandsatKelpBiomass_2025_Q3_withmetadata.nc` (knb-lter-sbc.74)
- **Patch definitions:** `cavanaugh_etal_mpyrifera_patch_defs_*.csv` (knb-lter-sbc.101)
