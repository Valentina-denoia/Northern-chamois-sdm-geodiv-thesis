# Northern Chamois SDM and geodiv project

**The Predictive Value of Multiscale Terrain Roughness in Species Distribution
Models of Northern Chamois (*Rupicapra rupicapra*) across the European Alps.**
Analysis code of the MSc thesis by Valentina De Noia, University of Bologna
(supervisor: Prof. Duccio Rocchini), academic year 2025/2026.

This repository contains the R workflow used for the analyses reported in the MSc thesis. The workflow is organised into 18 stages. Depending on the settings in `config/run_options.R`, stages can reuse archived intermediate objects or recompute outputs from the available source inputs. Each stage records verification checks in `outputs/verification/`, including comparisons with archived outputs from the original project. The numerical values listed in `config/thesis_reported_values.csv` are mapped to their source output tables and checked by `R/17_thesis_consistency.R`.

## Context and objectives

Species distribution models (SDMs) relate occurrence records to environmental
predictors. Topographic heterogeneity is one component of geodiversity and may
describe habitat structure that elevation and slope alone do not capture. The
thesis asks whether **detrended root-mean-square roughness (Sq)**, computed
from a 100-m DEM over windows of 1, 3, 5 and 9 km, improves the predictive
discrimination of SDMs for northern chamois across the Alpine Convention area
when it is added to a six-predictor baseline.

- **Species:** northern chamois, *Rupicapra rupicapra*. Records identified only to species level; four *R. r. cartusiana* records were retained.
- **Study area:** Alpine Convention perimeter (2025), 1-km EPSG:3035 grid (190,718 cells; 190,263 with complete predictors).
- **Period:** 2000–2020 for occurrences and environmental predictors.
- **Scope:** predictive comparison under spatial cross-validation. AUC measures discrimination between presences and background cells, not between presences and confirmed absences. The results are not estimates of occurrence probability or of causal effects.

## Analytical framework

| Scenario | Predictors |
|---|---|
| A (baseline) | Elevation, slope, BIO12 (annual precipitation), tree cover, grassland, bare/sparse cover |
| B, C, D, E | Baseline + detrended Sq at 1, 3, 5 or 9 km |

The scenarios are crossed with three algorithms: GLM and GAM (through `sdm`),
and probability Random Forest (`ranger`). Data consist of 2,705 presence cells
and 10,000 background cells, split into five spatial folds made of 100-km
hexagonal blocks (`blockCV`). This gives 75 evaluations, assessed by
held-out rank AUC, paired fold differences and the Continuous Boyce Index.
Sensitivity analyses: stable presences, 10-km exclusion, RAW and SLOPE terrain
controls, five background samples and 70/120-km partitions (290 further
models). Further outputs: permutation importance, marginal responses, Alpine
prediction maps and RF between-fold variability.
The full workflow, with a diagram, is in
[`docs/analytical_pipeline.md`](docs/analytical_pipeline.md).

## Repository structure

```
northern-chamois-sdm/
├── README.md                     this file
├── CITATION.cff                  citation metadata
├── run_pipeline.R                runs stages 00-17 in order
├── config/
│   ├── parameters.R              every analysis parameter and seed (values from the thesis)
│   ├── run_options.R             recompute or reuse switches; model engine
│   ├── archive_index.csv         English keys -> files of the original project archive
│   ├── column_dictionary.csv     archived column names -> English names
│   ├── thesis_reported_values.csv  every checked thesis value -> output table and expression
│   └── local_paths_template.R    copy to local_paths.R and set the archive folder
├── R/
│   ├── functions/                setup.R, models.R, roughness.R (documented in docs/functions.md)
│   ├── 00_environmental_predictors.R
│   ├── 01_occurrence_screening.R
│   ├── 02_multiscale_roughness.R
│   ├── 03_background_and_spatial_folds.R
│   ├── 04_modelling_dataset_and_collinearity.R
│   ├── 05_benchmark_models.R
│   ├── 06_gam_diagnostics.R
│   ├── 07_cv_diagnostics.R
│   ├── 08_sensitivity_stable_presences.R
│   ├── 09_sensitivity_exclusion_buffer.R
│   ├── 10_sensitivity_topographic_controls.R
│   ├── 11_sensitivity_background_replicates.R
│   ├── 12_sensitivity_spatial_partitions.R
│   ├── 13_permutation_importance.R
│   ├── 14_marginal_responses.R
│   ├── 15_prediction_maps.R
│   ├── 16_figures.R
│   └── 17_thesis_consistency.R
├── docs/
│   ├── analytical_pipeline.md    workflow, diagram, decisions, limits
│   ├── functions.md              every function and key argument explained
│   ├── data_sources.md           datasets, identifiers, availability
│   ├── figures.md, tables.md, sensitivity_analyses.md
│   ├── verification_report.md    what was reproduced, how, and what was not
│   ├── thesis_corrections.md     proposed corrections to the thesis (with evidence)
│   ├── final_assessment.md       consistency and reproducibility assessment
│   ├── reference_standard.md     conventions derived from the supervisor's repositories
│   └── appendix_A/               revised Appendix A (Word, highlighted) and its build scripts
└── outputs/
    ├── tables/                   all regenerated tables (CSV)
    ├── figures/                  Figures 4-11 (PNG)
    └── verification/             checks of every stage; thesis_consistency.md
```

Large intermediate files are written to `outputs/data/`, `outputs/models/`
and `outputs/maps/`. They are excluded from version control.

## Requirements

R 4.5.2 and the package versions of Table B.1 of the thesis: terra 1.9-50,
sf 1.1-3, data.table 1.18.6.1, blockCV 4.0-1, sdm 1.2-59, mgcv 1.9-3, ranger
0.18.0, geodiv 1.1.1, ecospat 4.1.4 and ggplot2 4.0.3. Also needed: patchwork,
scales, rnaturalearth (country borders in maps; optional) and xml2 (Appendix A
build only). Stage 17 records the session (`outputs/logs/sessionInfo.txt`).
The runs reported in `docs/verification_report.md` used R 4.5.2 on Windows 11.

```r
install.packages(c("terra", "sf", "data.table", "blockCV", "sdm", "mgcv", "ranger",
                   "geodiv", "ecospat", "ggplot2", "patchwork", "scales", "rnaturalearth", "xml2"))
```

## Reproducing the analyses

1. Obtain the project archive. It contains the GBIF download, the source
   rasters and the archived intermediate files; see
   [`docs/data_sources.md`](docs/data_sources.md).
2. Copy `config/local_paths_template.R` to `config/local_paths.R` and set
   `LOCAL_ARCHIVE_DIR`, or set the environment variable `CHAMOIS_ARCHIVE_DIR`.
3. From the repository root, run either of these:

   ```r
   Rscript run_pipeline.R          # all stages
   Rscript run_pipeline.R 05 13    # selected stages
   ```

4. Read `outputs/verification/thesis_consistency.md` and the per-stage
   `*_checks.csv` files. A stage stops if a required check fails. Checks
   marked `DIFFERENT` are documented, expected discrepancies.

Switches in `config/run_options.R` choose between reusing archived
intermediate objects and recomputing them: model refits, permutations, maps,
and the rebuild of predictors from the raw HDF/NetCDF files. With
`model_engine = "direct"`, GLMs and GAMs are fitted with `glm()` and
`mgcv::gam()` using exactly the specification that `sdm` builds. This gives
the same predictions as `sdm` (verified in stage 05) at a fraction of the run
time. `model_engine = "sdm"` uses `sdm` itself.

Every random step has a fixed seed, listed in `config/parameters.R`:
background (42), folds (42), RF (42 + fold), background replicates
(1043–1047), permutations (3000 + 100·fold + 10·predictor + repetition;
8000 + 100·fold + repetition), marginal profiles (42), GAM checks
(42 + model index; 100 + case). Long stages save each model's predictions
under `outputs/models/`, so an interrupted run resumes where it stopped.

## Inputs and outputs

| Stage group | Main inputs (archive keys) | Main outputs |
|---|---|---|
| 00–04 data | `alpine_perimeter`, `chelsa_monthly_dir`, `dem_native_bbox`, `modis_hdf_dir`, `esa_annual_dir`, `gbif_raw`, `elevation_moments_1km` | Predictor layers, presence cells, sampling design, modelling dataset, Tables 1, C.1, C.9, collinearity tables |
| 05–07 models and diagnostics | Modelling dataset, archived models | Tables 5, C.2–C.4, GAM diagnostics |
| 08–12 sensitivity | Modelling dataset, archived sensitivity datasets | Tables 6, 7, C.5–C.8 |
| 13–15 interpretation and maps | Scenario-C models, full-data models, predictor rasters | Figure 8–11 data, Table 8, maps |
| 16–17 | All outputs | Figures 4–11, consistency report |

## Verification summary

- Each of the 18 stages recorded its checks: **0 failures**.
- The archived results are reproduced exactly, both from the archived models
  and from refits: 75 benchmark models plus 290 sensitivity models, 2,145
  permutations, marginal curves and Alpine maps.
- The raw-to-result chain is re-executed from the archived sources: the GBIF
  download, CHELSA monthly files, MOD44B HDF files, ESA 2010–2020 NetCDF
  files and the native DEM mosaic. The background sample and spatial folds
  regenerate identically.
- 251 of 253 values printed in the thesis match at printed precision. The two
  exceptions are rounding slips, listed in
  [`docs/thesis_corrections.md`](docs/thesis_corrections.md).
- Known limitation: the archived 100-m DEM file was rewritten after the
  roughness layers were derived, so Sq is reproduced from the archived
  elevation moments rather than from that file.

Details: [`docs/verification_report.md`](docs/verification_report.md) and
[`docs/final_assessment.md`](docs/final_assessment.md).

## Data availability

The repository does not contain the original raw datasets. The analyses rely on publicly available environmental and occurrence data, together with archived intermediate files from the original project.

The main data sources are:

- **GBIF occurrence records:** original download DOI [10.15468/dl.ashdeu](https://doi.org/10.15468/dl.ashdeu). The download identifier refers to the occurrence dataset used in the analysis.
- **Alpine Convention Perimeter 2025:** official study-area boundary, DOI [10.48784/VK93-8P54](https://doi.org/10.48784/VK93-8P54), provided in EPSG:3035 under CC BY 4.0.
- **Copernicus DEM GLO-90:** global Digital Surface Model (DSM) at 90-m nominal resolution, DOI [10.5270/ESA-c5d3d65](https://doi.org/10.5270/ESA-c5d3d65). The product represents the Earth's surface, including vegetation and buildings.
- **CHELSA-monthly v2.1:** [official dataset page](https://www.chelsa-climate.org/datasets/chelsa_monthly). The product provides monthly climate data for 1979–2021. The study uses the 2000–2020 period.
- **MODIS MOD44B.061:** Vegetation Continuous Fields Yearly product, DOI [10.5067/MODIS/MOD44B.061](https://doi.org/10.5067/MODIS/MOD44B.061).
- **ESA CCI/C3S Land Cover:** land-cover classification maps derived from satellite observations, DOI [10.24381/CDS.006F2C9A](https://doi.org/10.24381/CDS.006F2C9A).

Each dataset remains subject to its original licence and terms of use. The processed modelling dataset is not included in the repository. Depositing it would support the reproduction of model fitting, evaluation and related tabular analyses without reprocessing the raw environmental rasters. Spatial prediction maps would still require the predictor rasters or archived prediction surfaces.

## Licence

The R code in this repository is distributed under the MIT License (see `LICENSE`). Third-party datasets and environmental products remain subject to the original providers' licences and terms of use. The availability of these materials in the repository does not supersede their original conditions of use.

## Authorship and citation

Valentina De Noia (author). MSc thesis, University of Bologna, 2026.

Supervisor: Prof. Duccio Rocchini, Department of Biological, Geological and Environmental Sciences, University of Bologna.

This repository accompanies the MSc thesis and provides the R scripts, analytical workflow, documentation and verification materials required to reproduce the reported analyses.

Please cite the thesis and the corresponding repository release when using the code or analytical outputs in scientific work. A permanent DOI will be added following the final archival release through Zenodo.

## Key references (from the thesis bibliography)

- Di Cola, V., Broennimann, O., Petitpierre, B., et al., 2017. ecospat: An R package to support spatial analyses and modeling of species niches and distributions. *Ecography* 40, 774–787. https://doi.org/10.1111/ecog.02671
- Karger, D.N., Conrad, O., Böhner, J., Kawohl, T., Kreft, H., Soria-Auza, R.W., Zimmermann, N.E., Linder, H.P., Kessler, M., 2017. Climatologies at high resolution for the earth's land surface areas. *Scientific Data* 4, 170122. https://doi.org/10.1038/sdata.2017.122
- Naimi, B., Araújo, M.B., 2016. sdm: a reproducible and extensible R platform for species distribution modelling. *Ecography* 39, 368–375. https://doi.org/10.1111/ecog.01881
- Rocchini, D., Garzon-Lopez, C.X., Marcantonio, M., et al., 2017. Anticipating species distributions: Handling sampling effort bias under a Bayesian framework. *Science of the Total Environment* 584–585, 282–290. https://doi.org/10.1016/j.scitotenv.2016.12.038
- Rocchini, D., Tordoni, E., Marchetto, E., et al., 2023. A quixotic view of spatial bias in modelling the distribution of species and their diversity. npj Biodiversity 2, 10. https://doi.org/10.1038/s44185-023-00014-6
- Smith, A.C., Dahlin, K.M., Record, S., Costanza, J.K., Wilson, A.M., Zarnetske, P.L., 2021. The geodiv R package: Tools for calculating gradient surface metrics. *Methods in Ecology and Evolution* 12, 2094–2100. https://doi.org/10.1111/2041-210X.13677
- Valavi, R., Elith, J., Lahoz-Monfort, J.J., Guillera-Arroita, G., 2019. blockCV: An R package for generating spatially or environmentally separated folds for k-fold cross-validation of species distribution models. *Methods in Ecology and Evolution* 10, 225–232. https://doi.org/10.1111/2041-210X.13107
- Wood, S.N., 2017. *Generalized Additive Models: An Introduction with R*, 2nd ed. Chapman and Hall/CRC. https://doi.org/10.1201/9781315370279
- Wright, M.N., Ziegler, A., 2017. ranger: A Fast Implementation of Random Forests for High Dimensional Data in C++ and R. *Journal of Statistical Software* 77, 1–17. https://doi.org/10.18637/jss.v077.i01
