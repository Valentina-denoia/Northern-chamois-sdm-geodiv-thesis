# Sensitivity analyses

Five sensitivity analyses test whether the paired improvement of scenario C
(Sq at 3 km) over the baseline A depends on design choices. Each analysis has
its own script, archived predictions, fold-wise output table and summary table. In
every analysis the archived values are compared with refitted values; the
comparison is recorded in `outputs/verification/<stage>_checks.csv`.

| Analysis | Question | Design | Models | Script | Outputs | Thesis |
|---|---|---|---|---|---|---|
| Geometrically stable presences | Does positional uncertainty near cell edges drive the result? | 1,880 presences whose uncertainty circle lies inside the cell; all 10,000 background cells; original folds | 3 algorithms × A, C × 5 folds = 30 | `R/08_sensitivity_stable_presences.R` | `table_6_stable_presences.csv`, `sensitivity_stable_presences_by_fold.csv` | Table 6 |
| 10-km training exclusion | Does spatial proximity between training and test data inflate the result? | Training rows within 10 km of any test row removed (mean 842.6 rows per fold) | GLM, GAM × A, C × 5 = 20 | `R/09_sensitivity_exclusion_buffer.R` | `table_6_buffer_10km.csv`, `buffer_10km_training_removals.csv` | Table 6 |
| Topographic controls | Is the gain specific to detrended roughness, or would any 3-km terrain descriptor do? | Sq replaced by undetrended dispersion (RAW) or by mean slope (SLOPE) at 3 km | 3 × 2 descriptors × 5 = 30 | `R/10_sensitivity_topographic_controls.R` | `table_7_topographic_controls.csv`, `table_C5_…`, `table_C6_…` | Table 7, Tables C.5–C.6 |
| Background replicates | Is the result specific to the background sample? | Five new samples of 10,000 cells (seeds 1043–1047); folds from the archived hexagons | 5 × 3 × 2 × 5 = 150 | `R/11_sensitivity_background_replicates.R` | `table_C7_background_replicates.csv` | Table C.7 |
| Spatial partitions | Is the result specific to 100-km blocks? | 70-km and 120-km hexagons (seed 42) | 2 × 3 × 2 × 5 = 60 | `R/12_sensitivity_spatial_partitions.R` | `table_C8_spatial_partitions.csv` | Table C.8 |

Total: 290 additional model evaluations, as stated in the thesis.

## Related robustness checks

| Check | Script | Output |
|---|---|---|
| GAM basis dimension: k-check, concurvity, refits with k = 20 | `R/06_gam_diagnostics.R` | `gam_k_check.csv`, `gam_concurvity.csv`, `gam_k20_sensitivity.csv` |
| Coordinate-uncertainty thresholds of 250 m and 1,000 m (record and cell counts only, no models) | `R/01_occurrence_screening.R` | `uncertainty_threshold_sensitivity.csv` |
| Permutation importance with 20 repetitions and a joint slope + Sq permutation | `R/13_permutation_importance.R` | `figure_8_importance_summary.csv`, `permutation_importance_grouped_summary.csv` |

## Note on the permutation seeds

The individual-permutation seed is 3000 + 100·fold + 10·j + r, where j is the
predictor index (1–7) and r the repetition (1–20). For r > 10 the same seed
occurs for two predictors: for example j = 1, r = 11 and j = 2, r = 1 both
give 3000 + 100·fold + 21. In those cases the same row order is applied to two
different predictors, in separate evaluations. Each evaluation still permutes
one predictor at a time, so the importance estimates stay unbiased. The
repetitions are, however, not fully independent across predictors. The
repository keeps the original seeds, because they reproduce the archived
values.

## Exploratory analysis not reported in the thesis

The archive contains `07_analisi_finale/25_USE_sensitivity/`, an exploratory
comparison of uniform environmental-space background sampling (USE; Da Re et
al., 2023) with geographic background sampling. The thesis presents USE
sampling as future work. This analysis is not part of the thesis results, and
the repository does not reproduce it. Its existence is recorded here for
transparency.
