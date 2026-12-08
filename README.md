# Northern Chamois SDM and geodiv project

**The Predictive Value of Multiscale Terrain Roughness in Species Distribution
Models of Northern Chamois (*Rupicapra rupicapra*) across the European Alps.**
Analysis code of the MSc thesis by Valentina De Noia, University of Bologna
(supervisor: Prof. Duccio Rocchini), academic year 2025/2026.

This repository accompanies the MSc thesis by Valentina
De Noia and provides a structured reconstruction of the
analytical workflow, together with modelling inputs,
archived predictions, geographical prediction surfaces,
analytical results and verification records.

The workflow comprises 18 stages covering environmental
data preparation, occurrence screening, spatial sampling,
species distribution modelling, sensitivity analyses and
model interpretation.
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
    ├── data/          Derived environmental and modelling inputs
    ├── models/        Archived held-out predictions
    ├── maps/          Geographical prediction surfaces
    ├── data_quality/  Archived environmental quality diagnostics
    ├── tables/        Analytical results and thesis tables
    ├── figures/       Computational figures
    ├── verification/  Numerical and technical checks
    └── logs/          Computational environment and execution records
```



## Requirements

The software versions used for the original analyses are documented in Table B.1 and the archived session information.

Subsequent verification sessions are recorded separately in `outputs/logs/current_audit_sessionInfo.txt` and `outputs/logs/current_audit_package_versions.csv`.

## Using the analytical workflow

The distributed analytical outputs can be inspected without refitting the models.

To verify the registered numerical values reported in the thesis, configure the original archive location through `config/local_paths.R` or the `CHAMOIS_ARCHIVE_DIR` environment variable.

From the repository root, run:     Rscript run_pipeline.R 17

Other analytical stages require explicit authorisation through `CHAMOIS_ALLOW_RECOMPUTE=TRUE`.

Any new analytical execution should be conducted in a separate working copy. Existing cached objects must not be interpreted as evidence of a newly executed model fit.

A fully independent recomputation requires the original inputs, the documented software environment, appropriate run options and fresh analytical output directories.

## Inputs and outputs

| Stage group | Main inputs (archive keys) | Main outputs |
|---|---|---|
| 00–04 data | `alpine_perimeter`, `chelsa_monthly_dir`, `dem_native_bbox`, `modis_hdf_dir`, `esa_annual_dir`, `gbif_raw`, `elevation_moments_1km` | Predictor layers, presence cells, sampling design, modelling dataset, Tables 1, C.1, C.9, collinearity tables |
| 05–07 models and diagnostics | Modelling dataset, archived models | Tables 5, C.2–C.4, GAM diagnostics |
| 08–12 sensitivity | Modelling dataset, archived sensitivity datasets | Tables 6, 7, C.5–C.8 |
| 13–15 interpretation and maps | Scenario-C models, full-data models, predictor rasters | Figure 8–11 data, Table 8, maps |
| 16–17 | All outputs | Figures 4–11, consistency report |

## Verification summary

## Verification summary

The original analytical results are retained in the distributed output files.

Independent recalculation of AUC from the stored held-out prediction vectors confirmed agreement with the reported metrics for all 75 benchmark evaluations and 290 supplementary evaluations.

Comparisons with the original project archive also confirmed numerical agreement for the 2,100 individual permutation evaluations, 45 grouped permutation evaluations and 120 marginal response estimates.

The 16 geographical prediction rasters were identical to their archived counterparts at file-checksum level.

These checks establish numerical consistency between the distributed outputs and the original archived results. They do not constitute a new end-to-end reconstruction from the native environmental products.

The availability and provenance of the original source files determine the extent to which the full workflow can be independently reconstructed. In particular, the available 100-m DEM differs from the version used to derive the original roughness surfaces.

Further details are provided in `docs/verification_report.md`.

## Data availability

The repository includes the processed modelling dataset, derived predictor rasters, archived prediction vectors, analytical tables and geographical prediction surfaces.

The complete native source datasets and fitted model objects are retained separately in the original project archive. Access to these materials remains subject to the applicable source-data licences and availability.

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
