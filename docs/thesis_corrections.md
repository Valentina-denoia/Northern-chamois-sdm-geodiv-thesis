# Proposed corrections to the thesis (Phase 8)

Each item gives the location in the thesis, the reason, the evidence (a
repository output or an archived file), and the exact change proposed. No
item changes a result or reinterprets the research. Most items correct the
wording, a reference, the precision of a number, or the description of the
code. Item numbers are stable; the priority column indicates what should be
fixed before submission.

| # | Location | Current text | Proposed text | Reason and evidence | Priority |
|---|---|---|---|---|---|
| 1 | Figure 10 (image) | Difference panels (c, f, i) drawn on a ±0.6 scale | Replace the image with `outputs/figures/figure_10_prediction_maps_A_C.png`, or with the archived `19_revisione_commenti_20261123/09_Figure10_diverging_A_C_difference.png` | The caption and Section 3.5 state a symmetric scale limited to ±0.173 (99th percentile; 1.0 % of values beyond). The image extracted from the thesis file shows a legend from −0.6 to 0.6. Stage 15 recomputes the limit (0.173473; 5,708 of 570,789 values beyond) | High |
| 2 | Section 3.4, GAM basis checks | "detrended 3-km roughness in fold 2 (k-index = 0.944, p < 0.0025, based on 400 test replications)" | "detrended 3-km roughness in fold 2 (k-index = 0.944, p < 0.005, based on 200 randomisations)" | The k-checks of the 25 original GAMs used `k.check(subsample = 5000, n.rep = 200)`. Stage 06 reproduces the archived k-indices and p-values exactly with these settings. With 200 randomisations the smallest non-zero p-value is 1/200 = 0.005. The 400 replications were used only for the k = 20 refits | High |
| 3 | Section 3.4, k = 20 refit | "…and predictions by 0.00015 on average" | "…and predictions by 0.00014 on average" | Mean absolute prediction change = 0.0001446 (archived `46_GAM_k20_predictive_sensitivity.csv`; recomputed in stage 06), which rounds to 0.00014 | Medium |
| 4 | References | Karger et al. (2017) and Karger et al. (2025) are cited in Section 2.3 (CHELSA v2.1) but are absent from the reference list | Add both entries. Take the bibliographic details from the CHELSA citation guidance and from the EnviDat record cited in the text (doi:10.16904/envidat.686) | Citation without a reference-list entry | High |
| 5 | References | "Della Chiesa and Piva, 2018" is cited in the Figure 3 caption but is absent from the reference list | Add the full reference of the source of the relief map | Citation without a reference-list entry | High |
| 6 | References (optional) | R is not cited | Consider adding "R Core Team (2025). R: A language and environment for statistical computing. R Foundation for Statistical Computing, Vienna, Austria." with the version used (4.5.2) | Common practice; the R version is already given in Appendix B | Low |
| 7 | Section 2 (companion repository paragraph) | "The companion repository (northern-chamois-sdm) contains the R code of the original analyses, transcribed from the archived R command history and organised by analytical stage, with each script reporting its source lines; the audit scripts…" | "The companion repository (northern-chamois-sdm) contains executable R scripts for every analytical stage (R/00–R/17), run in order by run_pipeline.R. Each stage recomputes its outputs from the archived inputs, compares them with the archived results and records the comparison; a final stage compares every value reported in this thesis with the regenerated outputs. Documentation covers the data sources, the functions, the correspondence between scripts, tables and figures, and the verification results." | The repository no longer consists of transcribed historical code and audit scripts. It is now an executable, verified pipeline | High |
| 8 | Appendix B.3 | Describes `R/` (transcribed code), `audit/`, `run_audit.R`, `tests/`, `docs/`, `provenance/`, and contains the placeholder "(URL)" | Describe the structure listed in the repository README (config/, R/ with R/functions/, docs/, outputs/) and insert the repository URL once it is published | The described files do not exist in the repository; "(URL)" is a placeholder | High |
| 9 | Appendix A (all listings) | Listings rely on undefined helpers (`fit_sdm()`, `fit_rf()`, `predict_archived()`, `sdm_fit()`, `model_archive_file()`, `out()`, `archive[[…]]`) and refer to files that do not exist (`run.R`, `R/audit.R`, `R/refit.R`, `R/benchmark.R`, `R/supplementary.R`) | Use the revised Appendix A (`docs/appendix_A/Appendix_A_revised_highlighted.docx`) | Each revised listing uses functions defined and documented in the repository | High |
| 10 | Appendix A, Listings A.4, A.7, A.9 | Italian column names and paths in the code (`"Algoritmo"`, `"cella_1km"`, `presenza`, `07_analisi_finale/…`) | Archived tables are read through `read_archive_table()`, which translates the column names; paths are given as keys of `config/archive_index.csv` | The code must be in English | High |
| 11 | Appendix A, Listing A.1 | `extract(baseline_raster[["Elevation_m"]], xy, ID = FALSE)[[1]]` | `extract(baseline_raster[["Elevation_m"]], xy)[[1]]` | With terra 1.9-50 (the version in Table B.1), `extract()` on a coordinate matrix does not accept `ID`; the call stops with "unused argument (ID = FALSE)" (observed when running stage 01) | High |
| 12 | Appendix A, Listing A.5 | `for (rep_i in 1:3)` (individual permutations) and `nrow(individual_results) == 315L` | `for (rep_i in 1:20)` and `2100L` | Figure 8 and Section 3.4 use 20 repetitions (2,100 evaluations). The listing showed the earlier three-repetition run | High |
| 13 | Appendix A, Listing A.1 caption | "(verbatim excerpt; console log, lines 1280–2578)" | "(condensed from R/01_occurrence_screening.R and R/03_background_and_spatial_folds.R)" | The listing is a condensed, restructured excerpt, not verbatim console text | Medium |
| 14 | Appendix A.2 text | "The original numerical verification reported a maximum absolute discrepancy of approximately 1.47 × 10⁻⁵ m across 60 comparisons." | Keep, and add the clarification given in the revised Appendix A (moment-based recomputation within 3.1 × 10⁻⁵ m; the archived 100-m DEM file was rewritten on 22 November 2026, so direct fits on the current file differ by up to 0.17 m) | Stage 02: archived moments reproduce the archived Sq. The DEM file's timestamp (22 Nov 2026 02:05) is later than the moments and Sq (15 Nov 2026) and the topographic direct checks (22 Nov 2026 01:52) | Medium |
| 15 | Appendix A intro | "…without establishing the precise historical treatment of MOD44B quality flags during preprocessing." | "…and the masking rule of the preprocessing code (values 0–100 retained before aggregation) reproduced all 21 archived annual tree-cover layers exactly when re-executed on the 42 HDF files." | Stage 00 with `rebuild_modis_from_hdf = TRUE`: 21 of 21 annual layers equal to the archived layers | Medium |
| 16 | Appendix A.9 | Body text formatted with the caption style ("Didascalia") | Body-text style | Layout consistency | Low |
| 17 | Appendix A, Listing A.7 caption | "Listing A .7." | "Listing A.7." | Typo | Low |
| 18 | Section 3.3 (distances) | "kmWithin 5 km (distance ≤ 5 km)…" | "Within 5 km (distance ≤ 5 km)…" | Stray characters | Low |
| 19 | Section 3.3 (proximity paragraph) | "…20.13%, 39.11%, 33.27%, 31.12% and 31.59% of withheld presence cells were located within 10 km…" | "…20.12%, 39.11%, …" | Fold 1: 129 of 641 test presences = 20.1248 %, which rounds to 20.12 %. The archived `CV_distanze_presenze_per_fold.csv` gives the same value | Medium |

## Values confirmed (no change needed)

Stage 17 compares the 253 values listed in `config/thesis_reported_values.csv`
with their regenerated values at the precision printed in the thesis:
**251 match**. The two mismatches are items 3 and 19 above, both last-digit
rounding slips. Items 1 and 2 concern how results are presented and
described, not the values themselves. The full comparison is in
`outputs/verification/thesis_consistency.md`.

## Points checked and found consistent

- Table 1 counts and the screening rule. The thesis describes the exclusion of
  COUNTRY_COORDINATE_MISMATCH records; the earlier history used
  `hasGeospatialIssues`. In the 24,254 in-domain records both flags select the
  same three records (stage 01), so the two descriptions are equivalent for
  these data.
- "Within 5 km" and "within 10 km" counts (357 and 820) use "≤". The thesis
  states "distance ≤ 5 km", which is consistent.
- The background sample and the 100-km folds are regenerated identically with
  blockCV 4.0-1 and sf 1.1-3 (stage 03).

## Not changed: exploratory work outside the thesis

`07_analisi_finale/25_USE_sensitivity/` contains an exploratory USE
background-sampling comparison that the thesis does not report (the thesis
presents USE as future work). No correction is proposed. If the analysis is
mentioned at all, it should be labelled as exploratory and unreviewed.
