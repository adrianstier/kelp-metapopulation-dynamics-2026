# Kelp Metapopulation Dynamics in Southern California

Spatiotemporal population modeling of giant kelp (*Macrocystis pyrifera*) using Landsat-derived canopy data from the Santa Barbara Coastal LTER.

## Overview

This project develops hierarchical spatiotemporal models to understand kelp metapopulation dynamics across the Southern California Bight. We use ~40 years of satellite-derived kelp canopy data to address questions about:

- **Patch heterogeneity**: Which patches disproportionately support the regional metapopulation?
- **Threshold dynamics**: What decline in local growth rates triggers metapopulation collapse?
- **Spatial synchrony**: Are there coherent regional clusters with distinct dynamics?
- **Spatial hydra effect**: Does local extinction promote subsequent recolonization?
- **Climate futures**: How will warming and altered ENSO/NPGO affect persistence?
- **Stress memory**: Do prior thermal exposures modify subsequent population responses?

## Team

- **Adrian Stier** (UCSB) - Lead
- **Raine Detmer** (UCSB) - Model implementation
- **Eric Ward** (NOAA) - sdmTMB guidance
- **Tom Bell** (WHOI) - Remote sensing, patch delineation
- **Li Kui** (UCSB MSI) - Data management
- **Halley Froehlich** (UCSB) - Kelp physiology

## Data Sources

| Data | Source | Package ID |
|------|--------|------------|
| Kelp canopy | SBC LTER | `knb-lter-sbc.74` |
| SST | NOAA OISST / MODIS | - |
| Wave height | CDIP / WaveWatch III | - |
| ENSO/NPGO | NOAA CPC / Di Lorenzo | - |

## Modeling Framework

We use [sdmTMB](https://github.com/pbs-assess/sdmTMB) to fit spatiotemporal generalized linear mixed models. The model hierarchy progresses through:

1. **Tier 1**: Baseline spatial model with fixed effects + spatial random field
2. **Tier 2**: Spatiotemporal dynamics (AR1/RW fields)
3. **Tier 3**: Spatially varying coefficients (SVCs)
4. **Tier 4**: Climate projections (fixed spatial structure)
5. **Tier 5**: Stress memory extensions (lagged thermal effects)

### Core Model Structure

```
log(kelp[t+1,i]) = log(kelp[t,i]) + U_i + β·X + ω(s) + ε(s,t)
```

Where:
- `U_i` = patch-specific intrinsic growth rate
- `β·X` = climate covariates (SST, waves, ENSO, NPGO)
- `ω(s)` = spatial random field
- `ε(s,t)` = spatiotemporal field

## Repository Structure

```
kelp-metapopulation-dynamics-2026/
├── README.md
├── docs/
│   └── kelp-metapop-prd.md      # Project requirements document
├── data/
│   ├── raw/                      # Original data (not tracked)
│   ├── processed/                # Analysis-ready datasets
│   └── metadata/                 # Data dictionaries
├── R/
│   ├── 00_setup.R               # Package installation, config
│   ├── 01_data_download.R       # Fetch SBC LTER & covariate data
│   ├── 02_data_processing.R     # Clean, merge, format
│   ├── 03_exploratory.R         # EDA and visualization
│   ├── 04_models_tier1.R        # Baseline spatial models
│   ├── 05_models_tier2.R        # Spatiotemporal models
│   ├── 06_models_tier3.R        # Spatially varying coefficients
│   ├── 07_models_tier4.R        # Climate projections
│   ├── 08_hydra_effect.R        # Occupancy dynamics analysis
│   └── functions/               # Helper functions
├── output/
│   ├── figures/
│   ├── tables/
│   └── models/                  # Saved model objects (not tracked)
└── manuscript/
```

## Getting Started

### Prerequisites

```r
# Core packages
install.packages(c("sdmTMB", "tidyverse", "sf", "terra", "here"))

# Additional dependencies
install.packages(c("DHARMa", "ggplot2", "patchwork", "viridis"))
```

### Quick Start

```r
# 1. Set up environment
source("R/00_setup.R")

# 2. Download data (requires SBC LTER access)
source("R/01_data_download.R")

# 3. Process data
source("R/02_data_processing.R")

# 4. Run exploratory analysis
source("R/03_exploratory.R")
```

## Key Outputs

- Patch-level intrinsic growth rates (`U_i`) mapped across the region
- Spatially varying climate sensitivity coefficients
- Hydra effect test (AR1 coefficient in occupancy model)
- Climate scenario projections under CMIP6
- Identification of source/sink patches and thermal refugia

## References

- Anderson SC et al. (2022). [sdmTMB](https://github.com/pbs-assess/sdmTMB)
- Castorani MCN et al. (2015). Connectivity in kelp forest dynamics. *Ecology Letters*
- Kavanaugh MT et al. (2014). Patch dynamics in giant kelp forests. *Ecology*
- Boettiger C et al. (2018). Spatial hydra effect. *PNAS*

## License

[TBD]

## Contact

- Project lead: Adrian Stier (astier@ucsb.edu)
- SBC LTER data: Li Kui (lkui@ucsb.edu)

## Literature

The [project literature library](literature/LITERATURE.md) contains **169 verified main PDFs**, a separate supplement, and an [annotated bibliography](literature/ANNOTATED_BIBLIOGRAPHY.md) with findings, limitations, model uses and explicit reading coverage. It draws on local repository literature, the central catalog and a live Zotero API search. [Model implications and data priorities](literature/MODEL_IMPLICATIONS.md) connect the evidence to canopy observation, biomass at return and future connectivity tests.

Use the [CSV index](literature/index/library.csv), [JSON index](literature/index/library.json), or [BibTeX](literature/references.bib) for citation management. [Six missing main PDFs](literature/MISSING_PDFS.md), corrected identities and duplicate records remain explicit in the [provenance audit](literature/PROVENANCE.md). Most annotations are based on targeted full-text review, not cover-to-cover verification.


The PDF collection, extracted full text and raw discovery snapshots are local-only. GitHub contains the annotated bibliography and citation indexes; PDF and audit-source links require the local collection.
