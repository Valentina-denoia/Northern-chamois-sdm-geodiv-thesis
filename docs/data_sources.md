# Data sources and availability

The repository contains code, configuration, small result tables and figures. It contains no input data. All inputs are public datasets, or products derived from them in the original project archive. `config/archive_index.csv` lists the location of each archived file. The table below gives each source as cited in the thesis.

| Input | Source and version (as cited in the thesis) | Identifier | Used for | Archive key(s) |
|---|---|---|---|---|
| Species occurrences | GBIF occurrence download of 13 November 2026 (GBIF.org, 2026) | doi:10.15468/dl.ashdeu | Presence cells (stage 01) | `gbif_raw` |
| Study-area boundary | Alpine Convention perimeter 2025 (Eurac Research and Permanent Secretariat of the Alpine Convention, 2025) | doi:10.48784/VK93-8P54 | 1-km grid and modelling domain (stage 00) | `alpine_perimeter` |
| Elevation | Copernicus DEM GLO-90 (European Space Agency) | doi:10.5270/ESA-c5d3d65 | Elevation, slope and the 100-m DEM for Sq (stages 00, 02, 10) | `dem_native_bbox`, `dem_100m`, `dem_100m_extended` |
| Precipitation | CHELSA v2.1 monthly precipitation 2000–2020 (cited in the text as Karger et al., 2017; Karger et al., 2025) | doi:10.16904/envidat.686 (as given in the thesis text) | BIO12 (stage 00) | `chelsa_monthly_dir` |
| Tree canopy cover | MODIS/Terra Vegetation Continuous Fields MOD44B Collection 6.1 (DiMiceli et al., 2022) | doi:10.5067/MODIS/MOD44B.061 | Mean tree cover 2000–2020 (stage 00) | `modis_hdf_dir`, `modis_annual_dir` |
| Land cover | ESA CCI / Copernicus C3S land-cover maps (Copernicus Climate Change Service, 2019) | doi:10.24381/CDS.006F2C9A | Grassland (class 130) and bare/sparse (150, 153, 200–202) fractions (stage 00) | `esa_netcdf_dir`, `esa_annual_dir` |

## What is in the archive and what is not

| Item | Status in the archive (checked by the stage scripts) |
|---|---|
| GBIF download (`occurrence.txt`, 379,264 records, with dataset metadata) | Present. Stage 01 reproduces every screening step exactly. |
| CHELSA monthly clips 2000–2020 (756 files: pr, tasmax, tasmin) | Present. Stage 00 rebuilds BIO12 exactly. The original global CHELSA files were clipped in the original project and are not archived. |
| MOD44B HDF files (42: tiles h18v04 and h19v04, 2000–2020) | Present. Stage 00 rebuilds all 21 annual tree-cover layers exactly. |
| ESA CCI / C3S NetCDF files | Only 2010–2020 (11 files) are present. The 2010–2020 annual fractions are rebuilt exactly. The 2000–2009 annual layers exist only as processed 1-km rasters. |
| Copernicus GLO-90 tiles | Not archived as tiles. The cropped native mosaic (`DEM_bbox_nativo.tif`) is present and reproduces the 1-km elevation and slope exactly. |
| 100-m DEM | Present, but the file was rewritten on 22 November 2026, after the elevation moments and Sq layers (15 November 2026) were produced. It is not byte-identical to the DEM used for Sq. See `docs/verification_report.md`. |

## Redistribution

Before depositing input data with the repository (for example on Zenodo), check the licence of each source. GBIF downloads carry the licences of their
constituent datasets, and the download citation must be given. 

## Derived topographic rasters

The distributed 1-km detrended Sq raster contains the second layer of the original two-layer raster, which represents roughness after removal of the local elevation trend.

The 3-, 5- and 9-km detrended Sq rasters are identical to the corresponding archived files.

The distributed RAW and SLOPE control rasters were masked to the modelling domain. Differences from the archived surfaces within shared valid cells are attributable to numerical precision.

The archived elevation moments and modelling predictors are retained because the available 100-m DEM was rewritten after the original roughness calculations. Reconstruction from the current DEM does not reproduce the original roughness surfaces exactly. CHELSA, MODIS and ESA CCI products each have their own terms of use. The repository provides code and derived summary tables only. Depositing the processed modelling dataset `Dataset_SDM_completo_12705_celle.rds`) together with the code would allow the modelling stages (05–17) to be reproduced without the raw rasters. The decision is the author's.

### Modelling dataset and metadata

The distributed modelling dataset retains the original 12,705 modelling observations, including their cell identifiers, coordinates, presence-background labels, spatial fold assignments and ten environmental predictors.

Column names have been standardised to English. In the distributed dataset, stable_assignment is coded as FALSE for background observations, and unavailable country information is represented by missing values.

These metadata conventions do not alter the environmental predictors, response variable or spatial partitioning used in the original modelling experiments.


