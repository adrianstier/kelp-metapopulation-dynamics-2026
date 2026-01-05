# Kelp Metapopulation Dynamics: Project Requirements Document

## Project Overview

Develop a spatiotemporal population model for giant kelp (*Macrocystis pyrifera*) in Southern California using Landsat-derived canopy data from the SBC LTER. The project aims to understand metapopulation resilience, identify key patches, and project population dynamics under future climate scenarios.

**Lead**: Adrian Stier (UCSB)  
**Key Collaborators**: Eric Ward (NOAA), Tom Bell (WHOI), Li Kui (UCSB MSI), Halley Froehlich (UCSB), Raine Detmer (UCSB)

---

## Research Questions

### Q1: Spatial Heterogeneity in Population Performance
Are there particularly valuable patches that disproportionately support the regional metapopulation? Which patches act as sources vs. sinks, and how stable are these roles over time?

### Q2: Threshold Dynamics
How much decline in local population growth rate (r) is required before regional-scale population dynamics shift? What are the tipping points for metapopulation collapse?

### Q3: Spatial Synchrony and Regional Structure
How similar are population dynamics across the Southern California Bight? Are there coherent regional clusters (e.g., north vs. south, mainland vs. islands) that respond differently to environmental forcing?

### Q4: Spatial Hydra Effect
Does local extinction promote subsequent colonization (negative temporal autocorrelation in occupancy)? This tests the "spatial hydra effect" hypothesis where disturbance-mediated mortality paradoxically benefits metapopulation persistence.

### Q5: Climate Futures
How will kelp metapopulation dynamics and stability change under projected warming, increased wave intensity, and altered ENSO/NPGO regimes?

### Q6: Stress Memory and Carryover Effects
Do kelp populations exhibit thermal "stress memory" where prior exposure modifies subsequent responses? What is the temporal window of these carryover effects?

### Q7: Nutrient Rescue
Does nutrient availability modify thermal tolerance at the population level? Can we detect a protective effect of high-nutrient conditions during thermal stress events?

---

## Core Model Framework

### Base State-Space Model (log scale)

```
kelp(t+1)_i = kelp(t)_i + U_i + β₁·ENSO + β₂·NPGO + β₃·SST + β₄·wave_height + σ_process
```

Where:
- `kelp(t)_i` = kelp biomass/canopy area at patch i, time t
- `U_i` = intrinsic growth rate for patch i (random effect)
- `β₁...β₄` = covariate effects (climate indices, local environment)
- `σ_process` = process variance (unexplained dynamics: urchins, predators, etc.)

### Recommended Implementation: sdmTMB

Eric Ward's [sdmTMB](https://github.com/pbs-assess/sdmTMB) package provides a spatial extension of glmmTMB suitable for this application.

**Key features to leverage:**

| Feature | Application |
|---------|-------------|
| Spatial random fields | Persistent site-level variation in growth rates |
| Spatiotemporal fields (AR1) | Test hydra effect via sign of AR1 parameter |
| Spatiotemporal fields (RW) | Capture non-stationary dynamics |
| Spatially varying coefficients (SVCs) | Estimate how SST/wave effects vary geographically |
| Time-varying coefficients (DLM) | Detect regime shifts in climate sensitivity |

### Model Hierarchy (Build Sequentially)

**Tier 1: Baseline spatial model**
- Fixed covariate effects
- Spatial random field (captures unexplained spatial structure)
- Gaussian or Tweedie observation model

**Tier 2: Spatiotemporal dynamics**
- Add AR1 or RW spatiotemporal fields
- Estimate temporal autocorrelation in residuals
- Test for hydra effect (negative AR1 in occupancy model)

**Tier 3: Spatially varying coefficients**
- Allow β coefficients to vary spatially
- Map geographic variation in climate sensitivity
- Identify thermal refugia vs. vulnerable areas

**Tier 4: Climate projections**
- Drop spatiotemporal fields (per Eric Ward)
- Retain spatial field + fixed/SVC effects
- Project under CMIP6 scenarios

**Tier 5: Stress memory extension**
- Add lagged thermal exposure terms
- Test different memory windows (seasonal, annual, multi-year)
- Interact with nutrient availability if data permit

---

## Data Requirements

### Primary Response Variable

**SBC LTER Landsat Kelp Canopy Data**
- Package ID: `knb-lter-sbc.74`
- URL: https://sbclter.msi.ucsb.edu/data/catalog/package/?package=knb-lter-sbc.74
- Contact: Li Kui (lkui@ucsb.edu), Tom Bell (tbell@whoi.edu)
- Temporal coverage: 1984–present (quarterly)
- Spatial coverage: Southern California Bight
- Resolution: 30m Landsat pixels, aggregated to patches

**Patch delineation**: Follow Kavanaugh et al. 2014 and Castorani et al. 2015 methodology. Confirm with Tom Bell on current best practices.

### Environmental Covariates

| Variable | Source | Resolution | Notes |
|----------|--------|------------|-------|
| SST | NOAA OISST or MODIS | Daily, 1km | Monthly means, anomalies, MHW metrics |
| Wave height | CDIP buoys or WaveWatch III | Hourly/3-hourly | Compute significant wave height, max |
| ENSO index | NOAA CPC (MEI, ONI) | Monthly | Lag structure TBD |
| NPGO index | Di Lorenzo | Monthly | |
| PDO index | NOAA | Monthly | May be redundant with NPGO |
| Nutrients (optional) | SBC LTER or satellite chl-a | Variable | For nutrient-rescue hypothesis |

### Derived Variables to Consider

- Cumulative degree-days above thermal threshold
- MHW duration, intensity, cumulative intensity
- Lagged SST (t-1, t-2, ... for stress memory)
- Seasonal timing of thermal stress
- Wave exposure during reproductive season

---

## Analytical Approaches by Research Question

### Q1 & Q3: Patch Value and Regional Structure
- Fit Tier 3 model with SVCs on growth rate
- Map U_i (intrinsic rates) across region
- Cluster patches by dynamic similarity (e.g., hierarchical clustering on time series)
- Sensitivity analysis: simulate removal of high-value patches

### Q2: Threshold Dynamics
- Fit models across range of simulated r declines
- Use stochastic simulations to estimate quasi-extinction probability
- Identify critical r threshold for metapopulation persistence

### Q4: Hydra Effect
- Fit presence-absence model (binomial/Bernoulli)
- AR1 spatiotemporal field
- Negative AR1 coefficient → support for hydra effect
- Consider occupancy-dependent AR1 (state-switching)

### Q5: Climate Projections
- Use Tier 4 model structure
- Drive with CMIP6 SST projections (multiple scenarios)
- Ensemble approach for uncertainty
- Reference: Owen Liu paper (ask Eric Ward for citation)

### Q6 & Q7: Stress Memory and Nutrient Effects
- Add lagged SST terms at multiple windows
- Interact cumulative thermal exposure with nutrient proxies
- Model comparison (AIC/LOOIC) for optimal lag structure

---

## Key References

### Foundational

- Kavanaugh MT et al. (2014). Patch dynamics in giant kelp forests. *Ecology*. [Patch delineation methods]
- Castorani MCN et al. (2015). Connectivity in kelp forest dynamics. *Ecology Letters*. [Metapopulation framework]
- Castorani MCN et al. (2017). Kelp forest synchrony. *Ecosphere*. [Regional synchrony patterns]

### Methodological

- Anderson SC et al. (2022). sdmTMB: Spatial generalized linear mixed effects models. https://github.com/pbs-assess/sdmTMB
- Thorson JT et al. (2017). Spatially varying coefficients. *Methods in Ecology and Evolution*.
- Thorson JT et al. (2019). Spatiotemporal models. *Ecology and Evolution*. https://doi.org/10.1111/ecog.05176

### Hydra Effect

- Boettiger C et al. (2018). From noise to knowledge: spatial hydra effect. *PNAS*. https://pubmed.ncbi.nlm.nih.gov/29046551/

### Kelp Physiology (Stress Memory)

- [Papers on kelp epigenetic stress memory - Halley Froehlich has specific refs]
- [Nutrient-thermal tolerance interaction papers - request from Halley]

### Climate Projections

- Owen Liu et al. (in press at time of 2023 correspondence) - climate futures methodology. Request from Eric Ward.

---

## Implementation Plan

### Phase 1: Data Assembly (Weeks 1-3)
- [ ] Download current SBC LTER kelp data
- [ ] Obtain/update patch delineation shapefile from Tom Bell
- [ ] Compile environmental covariate time series
- [ ] Create merged analysis-ready dataset
- [ ] Document data provenance and processing

### Phase 2: Exploratory Analysis (Weeks 4-6)
- [ ] Visualize kelp time series by patch/region
- [ ] Assess spatial and temporal autocorrelation structure
- [ ] Examine covariate distributions and correlations
- [ ] Identify data gaps and quality issues

### Phase 3: Model Development (Weeks 7-14)
- [ ] Fit Tier 1 baseline model
- [ ] Incrementally add complexity (Tiers 2-3)
- [ ] Model diagnostics (residuals, DHARMa, cross-validation)
- [ ] Compare model structures via AIC/LOOIC

### Phase 4: Inference (Weeks 15-18)
- [ ] Extract patch-level growth rates
- [ ] Map spatially varying coefficients
- [ ] Test hydra effect hypothesis
- [ ] Sensitivity analyses

### Phase 5: Projections (Weeks 19-24)
- [ ] Acquire CMIP6 projections for study region
- [ ] Implement Tier 4 projection model
- [ ] Run scenario ensemble
- [ ] Uncertainty quantification

### Phase 6: Manuscript (Weeks 25-32)
- [ ] Draft methods and results
- [ ] Create publication figures
- [ ] Circulate to co-authors
- [ ] Submit

---

## Repository Structure

```
kelp-metapop/
├── README.md
├── PRD.md                    # This document
├── data/
│   ├── raw/                  # Original data files (gitignored)
│   ├── processed/            # Analysis-ready datasets
│   └── metadata/             # Data dictionaries, provenance docs
├── R/
│   ├── 01_data_download.R    # Fetch SBC LTER data
│   ├── 02_data_processing.R  # Clean, merge, format
│   ├── 03_exploratory.R      # EDA and visualization
│   ├── 04_models_tier1.R     # Baseline spatial models
│   ├── 05_models_tier2.R     # Spatiotemporal models
│   ├── 06_models_tier3.R     # SVCs
│   ├── 07_projections.R      # Climate scenarios
│   └── functions/            # Helper functions
├── output/
│   ├── figures/
│   ├── tables/
│   └── model_objects/        # Saved model fits (gitignored)
├── docs/
│   └── meeting_notes/
└── manuscript/
```

---

## Open Questions

1. **Patch definition**: Should we use Kavanaugh/Castorani patches directly, or re-derive using updated methods? Tom Bell's input needed.

2. **Observation model**: Kelp canopy area is positive continuous with zeros—Tweedie? Delta-lognormal? Zero-inflated? Need to assess distribution.

3. **Temporal resolution**: Quarterly Landsat data—adequate for detecting stress memory? Consider higher-resolution approaches for specific questions.

4. **Connectivity**: Should model explicitly include dispersal/connectivity, or treat patches as independent (covered by spatial field)?

5. **Validation**: What independent data exist for model validation? PISCO diver surveys? Drone imagery?

6. **Computational**: sdmTMB can be slow for large spatial datasets. May need mesh optimization or subset analyses.

---

## Collaborator Roles

| Person | Contribution |
|--------|--------------|
| Adrian Stier | Lead, conceptual framework, supervision |
| Raine Detmer | Model implementation, analysis |
| Eric Ward | sdmTMB guidance, code review |
| Tom Bell | Data access, patch delineation, remote sensing expertise |
| Li Kui | Data management, SBC LTER liaison |
| Halley Froehlich | Kelp physiology, stress memory, thermal tolerance |

---

## Contact & Links

- SBC LTER Data: https://sbclter.msi.ucsb.edu/
- sdmTMB: https://github.com/pbs-assess/sdmTMB
- sdmTMB documentation: https://pbs-assess.github.io/sdmTMB/
- Eric Ward: eric.ward@noaa.gov
- Tom Bell: tbell@whoi.edu
- Li Kui: lkui@ucsb.edu
