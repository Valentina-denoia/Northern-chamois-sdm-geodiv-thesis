# Tables

Every table of the thesis that contains computed values is regenerated as a CSV
file in `outputs/tables/`. `R/17_thesis_consistency.R` then compares each value
printed in the thesis with its regenerated value, at the number of decimals
printed in the thesis. The value-by-value result is in
`outputs/verification/thesis_consistency.md`. The register behind it,
`config/thesis_reported_values.csv`, records the output table and the
row/column expression for each value, so every number has an identifiable
computational origin.

| Thesis table | Content | Script | Output file(s) | Parameters |
|---|---|---|---|---|
| Table 1 | Occurrence filtering | `R/01_occurrence_screening.R` | `table_1_occurrence_filtering.csv` | Uncertainty ≤ 500 m; years 2000–2020 |
| Table 2 | Predictors: sources, resolution, period | Descriptive. Values produced in `R/00_environmental_predictors.R` | `outputs/data/environment/baseline_predictors_1km.tif` | — |
| Table 3 | Roughness windows and scenarios | `R/02_multiscale_roughness.R`, `config/parameters.R` | `outputs/data/roughness/` | 10, 30, 50, 90 cells of 100 m |
| Table 4 | Algorithms and settings | `R/functions/models.R`, `config/parameters.R` | — | See `docs/functions.md` |
| Table 5 | Mean AUC ± SD; paired ΔAUC; positive folds | `R/05_benchmark_models.R` | `table_5_auc_summary.csv`, `table_C2_paired_delta_auc.csv` | Rank AUC; SD across 5 folds |
| Table 6 | Stable presences; 10-km exclusion | `R/08_…`, `R/09_…` | `table_6_stable_presences.csv`, `table_6_buffer_10km.csv` | 1,880 presences; 10,000 m |
| Table 7 | C − RAW and C − SLOPE | `R/10_sensitivity_topographic_controls.R` | `table_7_topographic_controls.csv` | 3 × 3 blocks |
| Table 8 | Map differences C − A | `R/15_prediction_maps.R` | `table_8_map_differences.csv` | Threshold 0.05 |
| Table B.1 | Package versions | `R/17_thesis_consistency.R` | `table_B1_package_versions.csv`, `outputs/logs/sessionInfo.txt` | — |
| Table C.1 | Presences, stable presences and background by fold | `R/03_background_and_spatial_folds.R` | `table_C1_fold_composition.csv` | — |
| Table C.2 | Paired ΔAUC (all scenarios) | `R/05_benchmark_models.R` | `table_C2_paired_delta_auc.csv` | — |
| Table C.3 | Paired ΔCBI, A versus C | `R/05_benchmark_models.R` | `table_C3_paired_delta_cbi.csv` | `ecospat.boyce` settings in `docs/functions.md` |
| Table C.4 | Distances and MESS novelty by fold | `R/07_cv_diagnostics.R` | `table_C4_cv_distances_novelty.csv`, `cv_distance_totals.csv` | Within d km uses ≤ d |
| Table C.5 | Mean AUC of A, C, RAW and SLOPE | `R/10_…` | `table_C5_topographic_controls_mean_auc.csv` | — |
| Table C.6 | Fold-wise AUC, topographic controls | `R/10_…` | `table_C6_topographic_controls_by_fold.csv` | — |
| Table C.7 | Background replicates | `R/11_sensitivity_background_replicates.R` | `table_C7_background_replicates.csv`, `sensitivity_background_replicate_means.csv` | Seeds 1043–1047 |
| Table C.8 | 70-, 100- and 120-km partitions | `R/12_sensitivity_spatial_partitions.R` | `table_C8_spatial_partitions.csv` | Seed 42 |
| Table C.9 | GBIF records by country | `R/01_occurrence_screening.R` | `table_C9_gbif_countries.csv` | — |
| Tables C.10–C.13 | Environmental domain, MOD44B quality, ESA transitions | Archived read-only audits (`55_final_data_quality`). Stage 00 rebuilds the underlying layers | Archived CSVs (keys `modis_qa_annual`, `modis_qa_overall`) | — |

Tables C.10–C.13 report quality diagnostics computed in the original project.
Stage 00 re-executes the processing those tables describe: MOD44B from the HDF
files and ESA 2010–2020 from NetCDF. It confirms that the processed layers can
be reproduced. The descriptive QA statistics themselves (for example the
pooled 86.97 % and 72.59 % MOD44B shares) are not recomputed and are taken
from the archive.

## Suggested supplementary tables

- `benchmark_metrics_75.csv`: fold-wise AUC and CBI of all 75 models.
- `collinearity_vif_training_folds.csv`: VIF within each training partition. Section 2.5 mentions this diagnostic but does not report its values.
- `uncertainty_threshold_sensitivity.csv`: records and cells at 250, 500 and 1,000 m.
