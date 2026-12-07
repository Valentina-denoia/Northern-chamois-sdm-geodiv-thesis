# Figures

All computational figures are produced by `R/16_figures.R`. The script draws
on outputs written by earlier stages; if a stage was not run, it reads the
archived equivalent instead. The PNG files are written to `outputs/figures/`
at 300 dpi.

Colours follow a fixed order. Algorithms: GLM blue `#2a78d6`, GAM orange
`#eb6834`, RF aqua `#1baf7a`. Folds 1–5 use the first five slots of the same
categorical palette. Magnitudes use a single-hue blue ramp. Differences use a
blue–grey–red diverging scale with a neutral midpoint. The palette is the
reference palette of the data-visualisation guidelines used for this
repository. The palette validator script needs Node.js, which was not
available, so it was not run on this machine.

The repository regenerates the content of each figure: data, scales and
encodings. Fonts, panel arrangement and annotation may differ from the images
pasted into the thesis. Where a figure parameter is stated in the thesis
(window sizes, colour limit, number of profiles), the code uses exactly that
value.

| Thesis figure | Content | Script and section | Source data | Parameters | Output file | Status |
|---|---|---|---|---|---|---|
| Figure 1 | Photograph of the species | — | Photograph | — | — | Not computational |
| Figure 2 | Methodological workflow | — | Hand-drawn diagram. An equivalent diagram is in `docs/analytical_pipeline.md` | — | — | Not computational |
| Figure 3 | Study area: locator (Wikivoyage, CC BY-SA) and relief (Della Chiesa and Piva, 2018) | — | Third-party maps | — | — | Not computational. See the corrections record about the missing reference |
| Figure 4 | 2,705 occupied 1-km cells and an enlarged example of aggregation | `R/16_figures.R`, Figure 4 | `outputs/data/occurrences/presence_cells_2705.csv`, `retained_records_500m.csv`, perimeter; Natural Earth country borders if `rnaturalearthdata` is installed (it was not, so borders were omitted in this run) | Example window: ±3 km around the cell with the most records | `figure_4_occurrence_cells.png` | Regenerated. The inset design differs from the thesis composite |
| Figure 5 | Detrended Sq at 1, 3, 5 and 9 km | Figure 5 | `outputs/data/roughness/Sq_detrended_<k>km.tif` (equal to the archived rasters) | Common scale 0 to the 99.5th percentile of all four layers (values above are shown at the top colour) | `figure_5_roughness_sq.png` | Regenerated. The upper colour limit is a presentation choice of this repository, because the thesis does not state its limit |
| Figure 6 | Five spatial folds with 100-km hexagons | Figure 6 | `outputs/data/model_dataset.rds`, archived `cv_spatial` blocks | — | `figure_6_spatial_folds.png` | Regenerated |
| Figure 7 | Fold-wise and mean paired ΔAUC, scenarios B–E minus A | Figure 7 | `outputs/tables/figure_7_paired_delta_auc_by_fold.csv` (stage 05) | — | `figure_7_paired_delta_auc.png` | Regenerated |
| Figure 8 | Permutation importance, scenario C (20 repetitions) | Figure 8 | `outputs/tables/figure_8_importance_summary.csv` (stage 13) | Mean ± 1 SD across fold means | `figure_8_permutation_importance.png` | Regenerated |
| Figure 9 | Marginal responses to Sq at 3 km | Figure 9 | `outputs/tables/figure_9_marginal_responses.csv` (stage 14) | 400 profiles, 40 values between the 5th and 95th percentiles | `figure_9_marginal_responses.png` | Regenerated |
| Figure 10 | Scenario A, scenario C and C − A for GLM, GAM and RF | Figure 10 | `outputs/maps/*_full_data.tif`, `*_C_minus_A.tif` (stage 15) | Difference limit ±0.173 (99th percentile of the pooled absolute differences) | `figure_10_prediction_maps_A_C.png` | Regenerated. See the note below |
| Figure 11 | RF fold mean and between-fold SD | Figure 11 | `outputs/maps/RF_C_3km_CVfold_mean.tif`, `_SD.tif` (stage 15) | SD with n − 1 | `figure_11_rf_between_fold_variability.png` | Regenerated |

**Figure 10.** The caption states the ±0.173 rule. The verification report of
23 November 2026 in the earlier repository recorded that the pasted image
still used a scale of ±0.6. The image in the current thesis file should be
checked against `figure_10_prediction_maps_A_C.png` before submission (see
`docs/thesis_corrections.md`).

## Suggested supplementary figures

These figures would be useful as supplementary material. They are not in the
thesis and are not produced by default.

- Fold-wise AUC for every algorithm and scenario (from `benchmark_metrics_75.csv`). It shows the between-fold spread behind Table 5.
- Paired ΔAUC under the alternative background samples and partitions (Tables C.7–C.8) as a dot plot.
- Maps of the 70-km and 120-km fold assignments (stage 12 outputs).
