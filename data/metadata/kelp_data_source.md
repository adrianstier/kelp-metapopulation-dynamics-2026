# Kelp Canopy Data Source

## Primary Data Package

**Title:** SBC LTER: Time series of quarterly NetCDF files of kelp biomass in the canopy from Landsat 5, 7 and 8, since 1984 (ongoing)

**Package ID:** knb-lter-sbc.74.30

**DOI:** [10.6073/pasta/2f4c9f58fd6f219c9b97fd35f339e679](https://doi.org/10.6073/pasta/2f4c9f58fd6f219c9b97fd35f339e679)

**URL:** https://sbclter.msi.ucsb.edu/data/catalog/package/?package=knb-lter-sbc.74

**Publication Date:** 2025-10-30

## Creators

- Bell, Tom W
- Cavanaugh, Kyle C
- Siegel, David A

## Contact

Santa Barbara Coastal LTER: sbclter@msi.ucsb.edu

## Temporal Coverage

- **Begin:** 1984-03-23
- **End:** 2025-09-30 (ongoing, updated quarterly)

## Spatial Coverage

Coastal areas of:
- Baja California, Mexico
- California, USA
- Oregon, USA
- Outer coast of Washington, USA
- Including offshore islands

## Data Description

### Variables

| Variable | Units | Description |
|----------|-------|-------------|
| `biomass` | wet kg / 900 m² pixel | Giant kelp (*Macrocystis pyrifera*) canopy biomass |
| `biomass_se` | wet kg / 900 m² pixel | Standard error of biomass estimate |
| `area` | m² canopy / 900 m² pixel | Kelp canopy area (giant kelp + bull kelp) |
| `area_se` | m² canopy / 900 m² pixel | Standard error of area estimate |
| `passes` | count | Number of Landsat images used for quarterly mean |
| `passes5` | count | Number of Landsat 4/5 TM images |
| `passes7` | count | Number of Landsat 7 ETM+ images |
| `passes8` | count | Number of Landsat 8/9 OLI images |

### Dimensions

- **Stations:** 594,190 (30 × 30 meter Landsat pixels)
- **Time steps:** 167 (quarterly observations, 1984-Q1 to 2025-Q3)

### Species

- **Giant kelp:** *Macrocystis pyrifera* (biomass and area)
- **Bull kelp:** *Nereocystis luetkeana* (area only)

Biomass data are provided only for the region where giant kelp is the dominant canopy-forming species (Año Nuevo, CA through Baja California).

## Methods Summary

1. **Satellite sensors:** Landsat 5 TM (1984-2011), Landsat 7 ETM+ (1999-present), Landsat 8/9 OLI (2013-present)

2. **Observation frequency:** 16-day repeat cycle per sensor; actual coverage irregular due to clouds, instrument issues

3. **Canopy area derivation:** Fractional cover of kelp canopy from satellite surface reflectance

4. **Biomass derivation:** Relationship between fractional cover and empirical measurements from SBC LTER SCUBA surveys

5. **Cross-sensor calibration:** Using simulated Landsat data derived from hyperspectral imagery

6. **Gap filling:** ETM+ scan line corrector errors filled using synchrony-based method

## File Information

**Filename:** `LandsatKelpBiomass_2025_Q3_withmetadata.nc`

**Format:** NetCDF (Network Common Data Form)

**Fill value:** -1 (indicates no data/missing)

## Citation

Bell TW, Cavanaugh KC, Siegel DA. 2025. SBC LTER: Time series of quarterly NetCDF files of kelp biomass in the canopy from Landsat 5, 7 and 8, since 1984. Environmental Data Initiative. https://doi.org/10.6073/pasta/2f4c9f58fd6f219c9b97fd35f339e679

## Related Publications

- Bell, T.W., K.C. Cavanaugh, and D.A. Siegel. 2015. Remote monitoring of giant kelp biomass and physiological condition: An evaluation of the potential for the Hyperspectral Infrared Imager (HyspIRI) mission. Remote Sensing of Environment 167: 218-228.

- Cavanaugh, K.C., D.A. Siegel, D.C. Reed, and P.E. Dennison. 2011. Environmental controls of giant-kelp biomass in the Santa Barbara Channel, California. Marine Ecology Progress Series 429: 1-17.

## Notes for Analysis

1. **Zeros vs. NA:** Fill value (-1) indicates missing data; 0 indicates observed absence of kelp

2. **Biomass vs. Area:** Biomass only available for giant kelp range; area includes bull kelp

3. **Sensor transitions:** Be aware of potential artifacts at sensor transition dates (2011, 2013)

4. **Quarterly aggregation:** Data are already aggregated to quarterly means; sub-quarterly variability not available
