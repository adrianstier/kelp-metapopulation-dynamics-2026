# Data Gaps Analysis

## What We Have

| Data | Status | Coverage | Source |
|------|--------|----------|--------|
| Kelp biomass/area (pixel-level) | **HAVE** | 1984-Q3 2025 | knb-lter-sbc.74 |
| Patch definitions | **HAVE** | Based on 1984-2011 | knb-lter-sbc.101 |
| Pre-aggregated patch biomass | **HAVE** | 1984-Q4 2022 | Tom Bell xlsx |
| **MEI v2 (ENSO)** | **HAVE** | 1979-2025 | `data/raw/climate_indices/mei_v2.data` |
| **NPGO** | **HAVE** | 1950-Sep 2025 | `data/raw/climate_indices/npgo.txt` |
| **ONI** | **HAVE** | 1950-present | `data/raw/climate_indices/oni.txt` |
| **PDO** | **HAVE** | 1854-present | `data/raw/climate_indices/pdo.dat` |
| **SST (partial)** | **PARTIAL** | 1984-1992 | `data/raw/sst/oisst_1984_1992.nc` |

---

## What We Need (by Research Question)

### Core Model (All Questions)

| Data | Status | Source | Priority | Action |
|------|--------|--------|----------|--------|
| **SST** | PARTIAL | NOAA OISST v2.1 | **CRITICAL** | Complete ERDDAP download (see below) |
| **Wave height** | MISSING | CDIP buoys or WaveWatch III | **CRITICAL** | Download from CDIP/NCEI |
| ~~ENSO index (MEI/ONI)~~ | ~~MISSING~~ | ~~NOAA CPC~~ | ~~HIGH~~ | ✅ Downloaded |
| ~~NPGO index~~ | ~~MISSING~~ | ~~Di Lorenzo website~~ | ~~HIGH~~ | ✅ Downloaded |
| ~~PDO index~~ | ~~MISSING~~ | ~~NOAA~~ | ~~MEDIUM~~ | ✅ Downloaded |

### Q5: Climate Projections

| Data | Status | Source | Priority | Action |
|------|--------|--------|----------|--------|
| **CMIP6 SST projections** | MISSING | ESGF | **HIGH** (for projections) | Download SSP126, SSP245, SSP585 |
| CMIP6 wave projections | MISSING | Various | LOW | Optional, complex |

### Q6-Q7: Stress Memory & Nutrient Rescue

| Data | Status | Source | Priority | Action |
|------|--------|--------|----------|--------|
| **Satellite chlorophyll-a** | MISSING | MODIS/VIIRS | MEDIUM | Proxy for nutrients |
| SBC LTER nutrient data | MISSING | knb-lter-sbc.* | LOW | Point measurements only |
| Upwelling index | MISSING | NOAA ERD | MEDIUM | Proxy for nutrients |

### Patch Coordinates for sdmTMB

| Data | Status | Notes |
|------|--------|-------|
| Patch centroids (lat/lon) | **Can derive** | From patch definitions |
| Patch centroids (UTM) | **Can derive** | Transform in R |

---

## Detailed Gap Analysis

### 1. SST Data — CRITICAL (PARTIALLY DOWNLOADED)

**Why needed:** Primary driver of kelp dynamics; required for ALL model tiers

**Status:** 1984-1992 downloaded. Need remaining years.

**Source:** NOAA OISST v2.1 (0.25° resolution, daily, 1982-present)
- Dataset: `ncdcOisst21Agg_LonPM180`
- ERDDAP: https://coastwatch.pfeg.noaa.gov/erddap/griddap/ncdcOisst21Agg_LonPM180.html

**Download Commands (run ONE at a time - ERDDAP rate limits!):**

```bash
# Already downloaded:
# oisst_1984_1992.nc ✓

# Need to download (wait ~5 min between each):
curl -g -o data/raw/sst/oisst_1993_2001.nc \
  "https://coastwatch.pfeg.noaa.gov/erddap/griddap/ncdcOisst21Agg_LonPM180.nc?sst[(1993-01-01T12:00:00Z):1:(2001-12-31T12:00:00Z)][(0.0):1:(0.0)][(32.5):1:(34.5)][(-120.75):1:(-117.0)]"

curl -g -o data/raw/sst/oisst_2002_2010.nc \
  "https://coastwatch.pfeg.noaa.gov/erddap/griddap/ncdcOisst21Agg_LonPM180.nc?sst[(2002-01-01T12:00:00Z):1:(2010-12-31T12:00:00Z)][(0.0):1:(0.0)][(32.5):1:(34.5)][(-120.75):1:(-117.0)]"

curl -g -o data/raw/sst/oisst_2011_2019.nc \
  "https://coastwatch.pfeg.noaa.gov/erddap/griddap/ncdcOisst21Agg_LonPM180.nc?sst[(2011-01-01T12:00:00Z):1:(2019-12-31T12:00:00Z)][(0.0):1:(0.0)][(32.5):1:(34.5)][(-120.75):1:(-117.0)]"

curl -g -o data/raw/sst/oisst_2020_2025.nc \
  "https://coastwatch.pfeg.noaa.gov/erddap/griddap/ncdcOisst21Agg_LonPM180.nc?sst[(2020-01-01T12:00:00Z):1:(2025-10-31T12:00:00Z)][(0.0):1:(0.0)][(32.5):1:(34.5)][(-120.75):1:(-117.0)]"
```

**Alternative: Use ERDDAP Web Interface**
1. Go to https://coastwatch.pfeg.noaa.gov/erddap/griddap/ncdcOisst21Agg_LonPM180.html
2. Set constraints:
   - time: 1993-01-01 to 2001-12-31 (repeat for each chunk)
   - zlev: 0
   - latitude: 32.5 to 34.5
   - longitude: -120.75 to -117.0
3. Select .nc file type and submit

**Variables to compute (R functions in `01_data_download.R`):**
- `load_sst_data()` - Load all NetCDF files
- `compute_monthly_sst()` - Monthly means and anomalies
- `compute_mhw_metrics()` - Marine heatwave metrics (Hobday et al. 2016)

---

### 2. Wave Height Data — CRITICAL

**Why needed:** Winter storms cause kelp mortality; wave exposure varies spatially

**Options:**
- **CDIP buoys** (point data, high quality)
  - Key buoys: 073 (La Jolla), 093 (San Pedro), 107 (Pt Loma), 191 (Harvest)
  - Need to interpolate to patch locations
  - https://cdip.ucsd.edu/

- **WaveWatch III hindcast** (gridded, 1979-present)
  - 0.5° resolution
  - NCEI THREDDS server
  - Easier for spatial coverage

**Variables to compute:**
- Monthly mean significant wave height (Hs)
- Monthly max Hs
- Seasonal wave exposure index (winter months)

**Estimated effort:** 4-8 hours (more complex than SST)

---

### 3. Climate Indices — ✅ DOWNLOADED

**Why needed:** Regional climate forcing; capture basin-scale variability

**Status:** All four indices downloaded to `data/raw/climate_indices/`

| Index | File | Coverage | Format |
|-------|------|----------|--------|
| MEI v2 (ENSO) | `mei_v2.data` | 1979-2025 | Year + 12 monthly cols |
| ONI | `oni.txt` | 1950-present | Season, Year, Anomaly |
| NPGO | `npgo.txt` | 1950-Sep 2025 | Year, Month, Value |
| PDO | `pdo.dat` | 1854-present | Year + 12 monthly cols |

**R function to load all indices:**
```r
source(here::here("R", "01_data_download.R"))
climate_indices <- load_climate_indices()  # Returns tidy tibble
```

---

### 4. CMIP6 Projections — FOR PHASE 5

**Why needed:** Project kelp futures under climate scenarios

**What to get:**
- Variable: `tos` (sea surface temperature)
- Scenarios: SSP1-2.6, SSP2-4.5, SSP5-8.5
- Models: Multi-model ensemble (5-10 GCMs)
- Period: 2015-2100

**Source:** ESGF (https://esgf-node.llnl.gov/search/cmip6/)

**Note:** Contact Eric Ward for Owen Liu paper methodology

**Estimated effort:** 1-2 days (large files, complex processing)

---

### 5. Nutrient Data — OPTIONAL

**Why needed:** Test nutrient-rescue hypothesis (Q7)

**Options:**
- **Satellite chlorophyll-a** (MODIS/VIIRS)
  - Proxy for nutrient availability
  - 4km resolution, 2002-present
  - ERDDAP accessible

- **Upwelling index**
  - NOAA ERD Bakun index
  - Monthly, by latitude
  - https://www.pfeg.noaa.gov/products/PFELData/upwell/

- **SBC LTER bottle nutrients**
  - Point measurements at fixed stations
  - May not cover all patches
  - knb-lter-sbc.* packages

**Estimated effort:** 4-8 hours

---

## Data Acquisition Priority

### Phase 1: Minimum Viable Model (1-2 days)

1. **Climate indices** — 30 min
   - Download MEI, ONI, NPGO, PDO
   - Format as monthly time series

2. **SST** — 4 hours
   - Download OISST for study region
   - Extract at patch locations
   - Compute monthly means and anomalies

3. **Wave height** — 4-8 hours
   - Start with CDIP buoy data
   - Or WaveWatch III if spatial coverage needed

### Phase 2: Full Analysis (1 week)

4. Process derived SST variables (MHW metrics, degree-days)
5. Add satellite chlorophyll-a for nutrient proxy
6. Quality control and gap-filling

### Phase 3: Projections (1-2 weeks)

7. Download CMIP6 SST projections
8. Bias-correct to observed climatology
9. Process for projection model inputs

---

## Quick Start Script

```r
# Download climate indices (run this first!)
source(here::here("R", "01_data_download.R"))

# This will attempt to download:
# - MEI v2 (ENSO)
# - ONI
# - PDO
# And provide instructions for:
# - NPGO (may need manual download)
# - SST (ERDDAP query)
# - Waves (CDIP/WaveWatch)
```

---

## Contacts for Data Help

| Data | Contact |
|------|---------|
| Kelp/Patches | Tom Bell (tbell@whoi.edu), Li Kui (lkui@ucsb.edu) |
| SST processing | NOAA CoastWatch helpdesk |
| Waves | CDIP (cdip@ucsd.edu) |
| Climate projections | Eric Ward (eric.ward@noaa.gov) |
| SBC LTER data | sbclter@msi.ucsb.edu |
