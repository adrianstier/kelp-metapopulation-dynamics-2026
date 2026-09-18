# What the literature changes for this model

This synthesis distinguishes published findings from proposed analyses. It does not change the fitted Stan models or claim that the present canopy series identifies demographic mechanisms. See the [current model results](../docs/transition_forecast_test_2026-09-16.md) and [model roadmap](../docs/state_space_model_roadmap.md).

## First priority: explain biomass when canopy returns

The current separate-canopy model improves some longer-horizon occurrence predictions but overpredicts biomass at first return. The literature supplies several competing explanations: new cohorts begin with small plants, surviving plants regrow fronds, and submerged plants reach the surface. Frond turnover can dominate biomass changes without whole-plant mortality. These mechanisms motivate a bounded comparison of return-specific biomass initialization and partial coupling between occurrence and biomass; they do not justify adding an unobserved, fully parameterized life cycle immediately. Relevant evidence: [Rodriguez et al. 2013](notes/p005060.md), [Parnell et al. 2026](notes/p006706.md), [Reed et al. 2026](notes/Ree0e6318.md), and the occupancy–abundance analogue in [Schulz et al. 2020](notes/p005058.md).

Keep the existing hurdle benchmark. Compare first-return biomass bias, predictive interval coverage and joint predictive score, alongside longer-horizon occurrence and absence-run behavior. Development holdouts already examined repeatedly should not be described as a fresh confirmatory test. A prospective wave-extension evaluation needs a frozen model and explicit accounting for environmental inputs available at issuance.

## Observation model before demographic interpretation

Reed et al. (2026) directly test canopy against underlying forest measurements and find that canopy is a much less reliable indicator of plant density, size and morphology than of subsurface biomass. Accordingly, the observable states should remain **canopy present/absent**, and a canopy return should remain a **canopy return**. Extinction, colonization and rescue require additional evidence. The older metapopulation papers' operational terminology should not silently become a stronger biological claim in this repository.

| Needed observation | What it distinguishes | Practical first step |
|---|---|---|
| Matched-date fine-resolution canopy or field canopy measurements | Detection/mapping error versus canopy change | Compare the same native footprints and seasons; assess small/sparse patches separately. [Cavanaugh et al. 2026](notes/p005143.md) provides a relevant mapping source. |
| Plant density, size, juvenile counts and ideally marked-plant survival | New cohort establishment versus growth of survivors | Match a subset of SBC/PISCO sites to patches; retain depth and sampled area. [Parnell et al. 2026](notes/p006706.md), [Malone et al. 2022](notes/p005632.md). |
| Frond initiation, loss and age/size structure | Senescence and regrowth versus whole-plant turnover | Use monthly SBC demographic measurements at calibration sites. [Rodriguez et al. 2013](notes/p005060.md). |
| Valid-pixel counts, scene dates and sensor/processing versions | Missing imagery versus observed zero | Preserve the existing observation mask and source versions. [Bell et al. 2020](notes/p003621.md), [Bell et al. 2023](notes/p005383.md). |

Field dry mass, remotely inferred wet canopy mass, canopy area and biomass per fixed habitat footprint are different quantities. Align units, dates, depth and area before fitting a calibration. Do not apply an unverified conversion factor or treat a survey transect as a whole patch.

## Connectivity: source production and transport are separate

[Castorani et al. 2017](notes/p008301.md) is a direct predecessor using the 469-patch system. It combines a seasonal canopy-to-fecundity relationship with directional transport times and spore losses; source fecundity varied strongly and materially improved explanatory connectivity measures. Its semester aggregation, habitat definition and transport interpolation assumptions need to be retained in any comparison with the current quarterly analysis.

[Wanner et al. 2024](notes/Wanner2024.md) relates modeled dispersal to kelp synchrony while controlling for environmental and geographic structure. Its symmetrized matrices serve a synchrony analysis; a recipient transition model should preserve source-to-recipient direction. The available modeled transport period also does not automatically cover today's updated canopy record.

[Detmer 2024](notes/p006700.md) supplies a competing interpretation: neighboring kelp can subsidize urchins with drift, reducing grazing and promoting establishment. Thus, a positive neighbor coefficient is not uniquely a spore-rescue effect. Shared nutrients and waves provide a further alternative, emphasized by [Castorani et al. 2022](notes/p004189.md).

For a later network test, acquire the actual transport-cell polygons and directional transit-time products, their dates, mapping rules and uncertainty; preserve source patch area and fecundity. Compare environmental-only, lagged source-biomass, and transport-weighted predictors using identical temporal targets. Test transport and spore-loss sensitivity. Grazer abundance/behavior and drift observations would be needed to distinguish demographic connectivity from material subsidy.

## Recovery requires suitable conditions after arrival

Artificial-reef studies show that substantial natural recruitment can occur kilometers from sources, while established understory can inhibit recruitment after canopy loss. Microscopic-stage survival also does not necessarily lead to successful sporophyte production. These findings support competing hypotheses rather than a universal dispersal-limitation explanation: [Reed et al. 2004](notes/p008343.md), [Reed et al. 2024](notes/p005061.md), [Edwards and Hernández-Carmona 2005](notes/R80106444.md), and [Ladah and Zertuche-González 2007](notes/R6b826f3a.md).

| Hypothesis for delayed return | Discriminating data | Observable prediction to test |
|---|---|---|
| Low propagule supply | Source fecundity, directional transport, settlement observations | Return depends on lagged incoming propagules after local suitability is accounted for. |
| Failed establishment | Juveniles, understory/turf cover, bottom light, substrate/sand | Propagules arrive but recruits fail where light, space or grazing constrain establishment. |
| Thermal/nutrient stress | Bottom temperature, nitrate/ammonium, tissue nitrogen, exposure duration | Growth or establishment remains low despite nearby sources; responses differ by stage. |
| Grazing or loss of predators | Exposed/cryptic urchins, predators, drift, intervention/disease history | Recovery changes following grazer or food-supply changes beyond physical forcing alone. |
| Canopy detection or emergence | Matched imagery plus subsurface plants | Surface return occurs without equivalent new recruitment. |

## Environmental records and validation

Coarse SST is a useful covariate, not a direct measure of benthic temperature or total nitrogen supply. Internal waves, regenerated ammonium and season-specific temperature–nitrate relationships can alter exposure. Prioritize a limited, well-matched bottom-temperature/nutrient calibration over adding many correlated climate indices. See [Leichter et al. 2023](notes/p004774.md), [Fram et al. 2008](notes/Ra0e4ce63.md), [Brzezinski et al. 2013](notes/Rede30551.md), and [Snyder et al. 2020](notes/Rb6465727.md).

The current historical wave variable is a spatial mean of per-pixel quarterly maximum significant wave height. It is not wave energy, orbital velocity or a measure of hours above a damaging threshold. Literature using those other metrics cannot supply an interchangeable coefficient. Retain the Bell/CDIP distinction and coverage uncertainty documented in the repository; evaluate timing and duration only when the source records support them. [Edwards 2019](notes/Rb02422bc.md) illustrates why event sequence matters.

Finally, good sampling diagnostics do not establish process/observation identifiability or useful forecasts. Use simulation recovery, prior sensitivity, predictive coverage and forward temporal tests appropriate to the question. [Auger-Méthé et al. 2021](notes/p004748.md) is the main methods guide; [Vehtari et al. 2017](notes/p005048.md) helps define scoring units but does not make ordinary pointwise LOO equivalent to future forecasting.
