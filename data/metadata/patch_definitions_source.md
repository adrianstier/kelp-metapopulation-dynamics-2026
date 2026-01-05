# Kelp Patch Definitions Data Source

## Data Package

**Title:** SBC LTER: Spatial definitions of giant kelp (Macrocystis pyrifera) patches in southern and central California

**Package ID:** knb-lter-sbc.101.2

**DOI:** [10.6073/pasta/97ef540ba3fc62dff50779533bb39466](https://doi.org/10.6073/pasta/97ef540ba3fc62dff50779533bb39466)

**Publication Date:** 2019-10-01

## Creators

- Cavanaugh, Kyle C (UCLA) - [ORCID](https://orcid.org/0000-0002-3313-0878)
- Siegel, David A (UCSB) - [ORCID](https://orcid.org/0000-0003-1674-3055)
- Raimondi, Peter T (UCSC)
- Alberto, Filipe (UW Milwaukee) - [ORCID](https://orcid.org/0000-0003-0593-3240)

## Contact

Santa Barbara Coastal LTER: sbclter@msi.ucsb.edu

## Temporal Coverage

- **Begin:** 1984-03-23
- **End:** 2011-11-09

(Patch definitions are based on this period but can be applied to later data)

## Spatial Coverage

### Central California
- Northern: 37.95°N
- Southern: 35.18°N
- Western: -122.78°E
- Eastern: -120.79°E

### Southern California (including Channel Islands)
- Northern: 35.18°N
- Southern: 32.50°N
- Western: -120.75°E
- Eastern: -117.13°E

## Data Files

### 1. Central California Patches

**Filename:** `cavanaugh_etal_mpyrifera_patch_defs_centralCA_20160926.csv`

**Download URL:** https://pasta.lternet.edu/package/data/eml/knb-lter-sbc/101/2/63b296fafc28d2fe2e1ba068fe3cd8e8

**Records:** 97,989 pixels

**MD5 Checksum:** bce8c7e73afb99a0c236365cdd6490c4

### 2. Southern California Patches

**Filename:** `cavanaugh_etal_mpyrifera_patch_defs_southernCA_20160926.csv`

**Download URL:** https://pasta.lternet.edu/package/data/eml/knb-lter-sbc/101/2/0d416cc00ad948c6befb2a97e9db6414

**Records:** 206,241 pixels

**MD5 Checksum:** f71e2173ba4259fa776a0279cdd5e46a

## Data Structure

| Column | Type | Description |
|--------|------|-------------|
| `patch_number` | string | Patch ID: region prefix + integer (unique within region) |
| `pixel_latitude` | decimal | Latitude of Landsat pixel center (degrees north) |
| `pixel_longitude` | decimal | Longitude of Landsat pixel center (degrees east) |

**Precision:** 1e-06 degrees (approximately 0.1 m)

## Methods Summary

Patches were delineated using a **spatial synchrony-based method** that avoids consolidating adjacent, independently-fluctuating local populations into "megapatches".

### Approach (Cavanaugh et al. 2014)

1. **Network theory modularity**: Optimally cluster Landsat pixels into patches based on:
   - Suitable habitat area (all areas containing giant kelp, 1984-2011)
   - Spatial synchrony of canopy biomass (1984-2011)

2. **Key innovation**: Avoids the "mega-patch problem" where traditional methods group dynamically independent populations together

3. **Output**: Each 30m Landsat pixel is assigned to a patch based on synchronized dynamics with neighboring pixels

## Key References

### Primary Method Paper

Cavanaugh KC, Siegel DA, Raimondi PT, Alberto F. 2014. **Patch definition in metapopulation analysis: a graph theory approach to solve the mega-patch problem.** *Ecology* 95:316-328. https://doi.org/10.1890/13-0221.1

### Application Paper

Castorani MCN, Reed DC, Alberto F, Bell TW, Simons RD, Cavanaugh KC, Siegel DA, Raimondi PT. 2015. **Connectivity structures local population dynamics: a long-term empirical test in a large metapopulation system.** *Ecology* 96:3141-3152.

## Usage Notes

1. **Pixel-to-Patch Mapping**: Join kelp biomass data to patches using lat/lon coordinates

2. **Patch Naming Convention**:
   - Format: `{region}_{number}`
   - Region prefixes distinguish central vs. southern California

3. **Coordinate Matching**: Landsat pixel coordinates should match between this file and the kelp biomass NetCDF

4. **Temporal Note**: Patch definitions are based on 1984-2011 data. For analyses extending beyond 2011, consider whether patch boundaries have shifted

5. **Aggregation**: Sum or average biomass/area across all pixels within each patch

## Citation

Cavanaugh KC, Siegel DA, Raimondi PT, Alberto F. 2019. SBC LTER: Spatial definitions of giant kelp (Macrocystis pyrifera) patches in southern and central California. Environmental Data Initiative. https://doi.org/10.6073/pasta/97ef540ba3fc62dff50779533bb39466

## License

Creative Commons Attribution 4.0 International (CC BY 4.0)
