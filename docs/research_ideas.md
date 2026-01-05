# Kelp Metapopulation Dynamics — Research Ideas

## Idea 1: Spatial Hydra Effect in Kelp Forests

| Component | Description |
|-----------|-------------|
| **Question** | Does local extinction paradoxically promote metapopulation persistence by preventing synchronization? |
| **Preliminary Data** | 40 years of quarterly kelp canopy data showing high turnover in some patches; Boettiger et al. (2018) demonstrated hydra effects in theoretical metapopulations |
| **Hypothesis** | Negative temporal autocorrelation in patch occupancy (ρ < 0 in AR1 model) indicates disturbance-mediated mortality benefits regional persistence |
| **Approach** | Fit occupancy model with AR1 spatiotemporal field using sdmTMB; estimate ρ coefficient; compare patches with positive vs. negative autocorrelation |
| **Payoff** | Fundamental insight into metapopulation dynamics; may explain why kelp forests persist despite frequent local extinctions; informs MPA network design |

---

## Idea 2: Thermal Refugia Identification

| Component | Description |
|-----------|-------------|
| **Question** | Which kelp patches show reduced sensitivity to warming, and what makes them thermal refugia? |
| **Preliminary Data** | Strong SST-kelp relationships in literature; spatial heterogeneity in kelp response visible in time series; upwelling patterns vary spatially |
| **Hypothesis** | Patches in upwelling zones or with deep-water connections will have lower (less negative) spatially varying SST coefficients |
| **Approach** | Fit sdmTMB model with spatially varying coefficient on SST; map coefficient values; overlay with oceanographic features (upwelling, bathymetry) |
| **Payoff** | Prioritize conservation of climate-resilient patches; guide kelp restoration site selection; predict which areas will retain kelp under future warming |

---

## Idea 3: Source-Sink Metapopulation Structure

| Component | Description |
|-----------|-------------|
| **Question** | Are there "keystone" patches that disproportionately support regional kelp persistence? |
| **Preliminary Data** | Patch-level biomass shows 10-100x variation in mean abundance; Castorani et al. (2015) found connectivity structures local dynamics |
| **Hypothesis** | A small fraction of patches (10-20%) contribute disproportionately (>50%) to regional kelp production and serve as demographic sources |
| **Approach** | Extract patch-specific intrinsic growth rates (Uᵢ) from sdmTMB; simulate patch removal scenarios; quantify metapopulation sensitivity |
| **Payoff** | Identify high-value patches for protection; inform MPA placement; understand vulnerability if source patches are lost |

---

## Idea 4: ENSO-Driven Regime Shifts

| Component | Description |
|-----------|-------------|
| **Question** | Has kelp sensitivity to ENSO changed over time, and are we approaching a tipping point? |
| **Preliminary Data** | Major kelp declines during 1982-83, 1997-98, 2014-16 El Niños; but recovery patterns differ; recent warm blob + El Niño double hit |
| **Hypothesis** | Time-varying ENSO coefficients will reveal increasing sensitivity (more negative effect) in recent decades due to baseline warming |
| **Approach** | Fit dynamic linear model (DLM) with time-varying ENSO coefficient; test for regime shift around 2014-16; project under ENSO scenarios |
| **Payoff** | Detect early warning of regime shift; forecast kelp under future ENSO variability; understand cumulative stress effects |

---

## Idea 5: Stress Memory and Carryover Effects

| Component | Description |
|-----------|-------------|
| **Question** | Do kelp populations exhibit "stress memory" where prior thermal exposure modifies subsequent responses? |
| **Preliminary Data** | Epigenetic stress memory documented in some marine organisms; 2014-16 MHW followed by incomplete recovery in some patches |
| **Hypothesis** | Lagged SST terms (1-2 years prior) will have significant negative effects on kelp, indicating carryover stress |
| **Approach** | Add lagged cumulative thermal exposure terms to model; test different memory windows (seasonal, annual, multi-year); compare AIC |
| **Payoff** | Understand why some patches fail to recover; inform projections that account for stress history; identify recovery timescales |

---

## Idea 6: Nutrient-Thermal Interaction (Nutrient Rescue)

| Component | Description |
|-----------|-------------|
| **Question** | Does high nutrient availability buffer kelp against thermal stress? |
| **Preliminary Data** | Kelp growth limited by nutrients in summer; upwelling brings cold, nutrient-rich water; some warm patches maintain kelp |
| **Hypothesis** | Interaction term between SST and nutrient proxy (chlorophyll-a or upwelling index) will be positive — high nutrients reduce thermal damage |
| **Approach** | Add SST × nutrient interaction to model; map spatial variation in protective effect; identify nutrient-rich thermal refugia |
| **Payoff** | Management implications for nutrient pollution near kelp; identify patches where nutrient subsidies offset warming; restoration targeting |

---

## Idea 7: Regional Synchrony Clusters

| Component | Description |
|-----------|-------------|
| **Question** | Are there coherent regional clusters that respond differently to environmental forcing? |
| **Preliminary Data** | Islands vs. mainland may differ; north vs. south gradients in SST and wave exposure; Castorani et al. (2017) found regional synchrony patterns |
| **Hypothesis** | Hierarchical clustering on kelp dynamics will reveal 3-5 distinct regional units with different environmental drivers |
| **Approach** | Cluster patches by correlation in kelp time series; test whether clusters map to geography (islands, mainland regions); fit region-specific models |
| **Payoff** | Inform spatially-explicit management; understand differential vulnerability; design monitoring networks that capture regional diversity |

---

## Idea 8: Climate Futures Ensemble

| Component | Description |
|-----------|-------------|
| **Question** | How will kelp metapopulation persistence change under different climate scenarios (SSP1-2.6, SSP2-4.5, SSP5-8.5)? |
| **Preliminary Data** | CMIP6 projections available; Owen Liu et al. methodology for projecting sdmTMB models; baseline spatial structure characterized |
| **Hypothesis** | Under SSP5-8.5, >50% decline in regional kelp by 2100; SSP1-2.6 allows persistence; northern refugia emerge |
| **Approach** | Fit projection-ready model (drop spatiotemporal field); drive with CMIP6 SST scenarios; ensemble across GCMs; quantify uncertainty |
| **Payoff** | Inform climate adaptation planning; identify future refugia; quantify mitigation benefits for kelp ecosystems |

---

## Priority Ranking

| Priority | Idea | Rationale |
|----------|------|-----------|
| 1 | Thermal Refugia | Directly actionable for conservation; builds on Tier 3 SVC model |
| 2 | Source-Sink Structure | Fundamental to metapopulation framework; informs MPA design |
| 3 | Hydra Effect | Novel test of theory; uses existing occupancy model framework |
| 4 | Climate Futures | High impact but requires CMIP6 data acquisition |
| 5 | ENSO Regime Shifts | Timely given recent events; requires DLM extension |
| 6 | Regional Clusters | Exploratory but sets up other analyses |
| 7 | Stress Memory | Mechanistically interesting but data-limited |
| 8 | Nutrient Rescue | Requires additional nutrient data; lower priority |
