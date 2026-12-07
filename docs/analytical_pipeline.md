# Analytical pipeline

This page describes the workflow as it was carried out for the thesis, stage
by stage. It gives the inputs, the operations and the outputs of each stage,
and the script that reproduces it. Verification results are reported in
`docs/verification_report.md`. Each run also writes them to
`outputs/verification/<stage>_checks.csv`.

## Workflow diagram

```mermaid
flowchart TD
  subgraph S["Sources (public)"]
    GBIF["GBIF download<br/>379,264 records"]
    AC["Alpine Convention<br/>perimeter 2025"]
    DEM["Copernicus GLO-90"]
    CH["CHELSA v2.1 monthly<br/>precipitation 2000-2020"]
    MOD["MOD44B C6.1<br/>tree cover 2000-2020"]
    ESA["ESA CCI / C3S<br/>land cover 2000-2020"]
  end
  AC --> G["00 · 1-km EPSG:3035 grid<br/>190,718 cells"]
  DEM --> P["00 · Baseline predictors<br/>elevation, slope, BIO12,<br/>tree cover, grassland, bare/sparse"]
  CH --> P
  MOD --> P
  ESA --> P
  G --> P
  P --> D["00 · Modelling domain<br/>190,263 complete cells"]
  DEM --> R["02 · Detrended Sq<br/>1, 3, 5, 9 km (100-m DEM)"]
  GBIF --> O["01 · Screening and aggregation<br/>24,251 records → 2,705 cells<br/>(1,880 stable)"]
  D --> O
  O --> B["03 · Background (10,000, seed 42)<br/>+ 100-km hexagonal blocks, k = 5"]
  D --> B
  R --> M["04 · Modelling dataset<br/>12,705 rows · collinearity"]
  B --> M
  P --> M
  M --> E["05 · Benchmark<br/>GLM, GAM, RF × scenarios A-E × 5 folds<br/>= 75 models: AUC, CBI, paired ΔAUC"]
  E --> GD["06 · GAM k-check,<br/>concurvity, k = 20"]
  E --> CV["07 · CV distances,<br/>MESS, autocorrelation"]
  M --> SA["08-12 · Sensitivity (290 models)<br/>stable presences · 10-km exclusion ·<br/>RAW/SLOPE controls · 5 background samples ·<br/>70/120-km blocks"]
  E --> PI["13 · Permutation importance<br/>2,100 + 45 evaluations"]
  M --> MR["14 · Marginal responses<br/>(full-data models)"]
  M --> MP["15 · Alpine maps A, C, C − A;<br/>RF fold mean and SD"]
  E --> F["16 · Figures 4-11"]
  SA --> F
  PI --> F
  MR --> F
  MP --> F
  F --> T["17 · Comparison with every<br/>value printed in the thesis"]
```

## Stages

| Stage | Script | Inputs | Operations (parameters as in the thesis) | Outputs | Thesis |
|---|---|---|---|---|---|
| 00 | `R/00_environmental_predictors.R` | Perimeter, CHELSA monthly clips, native GLO-90 mosaic and slope, MOD44B HDF or annual layers, ESA annual layers | `rasterize(touches = FALSE)` on a 1-km grid snapped to multiples of 1,000 m. Monthly means of 2000–2020 precipitation, summed to BIO12. `project(method = "mean")` to the grid. MOD44B values outside 0–100 masked, then annual means of valid years. ESA class fractions (`method = "average"`), then annual means. | Grid, six-layer baseline stack, modelling domain (190,263 cells) | Section 2.1, 2.3; Table 2 |
| 01 | `R/01_occurrence_screening.R` | `occurrence.txt` | Species, years 2000–2020, valid coordinates, uncertainty ≤ 500 m. Projection to EPSG:3035 and cell assignment. Removal of records outside cells with valid elevation, and of COUNTRY_COORDINATE_MISMATCH records. One record per cell, preferring stable assignment, then lower uncertainty, then larger margin. | 24,251 records, 2,705 presence cells, 1,880 stable cells; Tables 1 and C.9 | Section 2.2; Table 1 |
| 02 | `R/02_multiscale_roughness.R` | Extended 100-m DEM, block moments | Block moments, then window sums, then plane-fit residual variance. Direct least-squares checks on 60 windows. | Sq at 1, 3, 5 and 9 km | Section 2.4; Table 3; Figure 5 |
| 03 | `R/03_background_and_spatial_folds.R` | Presence cells, modelling domain | `set.seed(42)`; 10,000 background cells from 187,558. `cv_spatial(k = 5, size = 100 km, hexagon, random, 100 iterations, balanced, presence_bg)` | Sampling design and folds; Table C.1 | Sections 2.2.2, 2.6; Figure 6 |
| 04 | `R/04_modelling_dataset_and_collinearity.R` | Design, predictor rasters | Extraction at 12,705 cells. Spearman ρ. VIF on the modelling observations, on 10,000 grid cells and within training folds. BIO5/BIO6 diagnostics. | Modelling dataset; collinearity tables | Sections 2.3, 2.5, 3.1 |
| 05 | `R/05_benchmark_models.R` | Modelling dataset | `sdm` GLM/GAM and `ranger` RF (500 trees, mtry 2, node size 10, seed 42 + fold) for 5 scenarios × 5 folds. Rank AUC and CBI. Paired differences from scenario A. | 75-model metrics; Tables 5, C.2, C.3 | Sections 2.5–2.6, 3.2; Figure 7 |
| 06 | `R/06_gam_diagnostics.R` | 25 GAMs | `k.check` (200 randomisations), `concurvity(full = TRUE)`, k = 20 refits of flagged smooths | Diagnostic tables | Section 3.4; Appendix B.2 |
| 07 | `R/07_cv_diagnostics.R` | Dataset, CV object | Nearest training-presence distances; MESS (`cv_summary`); variogram ranges | Table C.4 | Sections 2.6, 3.3 |
| 08 | `R/08_sensitivity_stable_presences.R` | Dataset | 1,880 stable presences with all background cells; A and C; 3 algorithms | 30 models; Table 6 | Section 2.7; Table 6 |
| 09 | `R/09_sensitivity_exclusion_buffer.R` | Dataset | Training rows within 10 km of any test row removed; GLM and GAM | 20 models; Table 6 | Section 2.7; Table 6 |
| 10 | `R/10_sensitivity_topographic_controls.R` | Moments, 100-m slope | RAW (undetrended dispersion) and SLOPE (mean slope) at 3 km replace Sq | 30 models; Tables 7, C.5, C.6 | Section 2.7; Table 7 |
| 11 | `R/11_sensitivity_background_replicates.R` | Dataset, archived blocks | Seeds 1043–1047; folds from the archived hexagons | 150 models; Table C.7 | Table C.7 |
| 12 | `R/12_sensitivity_spatial_partitions.R` | Dataset | 70-km and 120-km hexagons (seed 42) | 60 models; Table C.8 | Table C.8 |
| 13 | `R/13_permutation_importance.R` | Scenario-C fold models | 20 permutations per predictor and fold (seed 3000 + 100·fold + 10·predictor + repetition); joint slope + Sq permutation (seed 8000 + 100·fold + repetition) | 2,100 + 45 evaluations | Section 3.4; Figure 8 |
| 14 | `R/14_marginal_responses.R` | Full-data scenario-C models | 400 profiles (seed 42) × 40 Sq values between the 5th and 95th percentiles | Response curves | Figure 9 |
| 15 | `R/15_prediction_maps.R` | Full-data models, RF fold models, predictor rasters | Projection over 190,263 cells; C − A; 99th-percentile colour limit; RF fold mean and SD | Maps; Table 8 | Section 3.5; Figures 10–11; Table 8 |
| 16 | `R/16_figures.R` | Outputs of 00–15 | ggplot2 figures | `outputs/figures/` | Figures 4–11 |
| 17 | `R/17_thesis_consistency.R` | All output tables | Each printed value compared with its regenerated value at the printed precision | `outputs/verification/thesis_consistency.*` | All |

## Decisions recorded in the code (from the thesis, not introduced here)

- AUC is computed from ranks. It measures discrimination between presences and
  background cells, not between presences and confirmed absences.
- The archived fold assignment is the reference for every model. Stage 03
  regenerates it to show that the design can be reproduced.
- The 10-km exclusion analysis covers GLM and GAM only, as stated in Appendix
  A.7.
- Permutation importance is computed within held-out folds. Fold means, not
  individual permutations, are the units summarised.
- Full-data models are used only for maps and marginal responses, never for
  evaluation.

## What cannot be reproduced from the archive

| Item | Reason |
|---|---|
| Download and clipping of the global CHELSA files, and the GLO-90 tile mosaic | The global source files are not archived. The processing starts from the archived clips and the cropped mosaic. |
| ESA annual layers 2000–2009 | The NetCDF sources for these years are not in the archive. The processed 1-km layers are used. |
| Sq from the DEM file now in the archive | The DEM file was rewritten after Sq was derived. Sq is therefore taken from the archived block moments (see the verification report). |
| Figures 1–3 | A photograph, a hand-drawn diagram and third-party maps. |
