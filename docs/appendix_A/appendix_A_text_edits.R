# Text edits applied to the prose and captions of Appendix A by build_appendix_A_docx.R.
# Keys are block positions within Appendix A (1 = the Appendix A heading), as listed
# in docs/appendix_A/original/appendix_A_blocks.csv. Each edit is either
#   append:  new text added at the end of the paragraph (highlighted),
#   replace: 'old' shown as deleted and 'new' shown as added (both highlighted),
#   style:   paragraph style changed (layout only).
# Every statement added here is supported by a repository output named in
# docs/appendix_A/README.md.

# Evidence: outputs/verification/05_benchmark_checks.csv (refits: maximum prediction
# difference 0 for GLM, GAM and RF; sdm cross-check on 10 models: 0) and
# outputs/verification/00-04 checks (preprocessing re-executed).
REFIT_SENTENCE <- paste(
  "In the companion repository, refitting all 75 models from the archived modelling dataset",
  "reproduced the archived held-out predictions exactly (maximum absolute difference 0 for GLM,",
  "GAM and RF; ten refits made with sdm itself gave the same result). The preprocessing was also",
  "re-executed from the archived source files (GBIF download, CHELSA monthly files, the 42 MOD44B",
  "HDF files, the 2010-2020 ESA NetCDF files and the native Copernicus DEM mosaic) and reproduced",
  "the archived predictor layers, presence cells, background sample and spatial folds. The",
  "2000-2009 ESA source files are not in the archive, and the 100-m DEM file was rewritten after",
  "the roughness surfaces had been derived (Section A.2).")
BENCHMARK_REFIT_SENTENCE <- paste(
  "With refitting enabled, the loop reproduces the archived held-out predictions of all 75 models exactly.")

NOTE_TEXT <- list(
  highlighted = paste(
    "Revised Appendix A, editable copy. Yellow highlight marks text that was added or modified;",
    "yellow highlight with strikethrough marks text that was deleted. Empty spacer paragraphs were",
    "removed for a more compact layout, and one paragraph previously formatted as a caption (A.9) is",
    "formatted as body text. Every listing is a condensed excerpt of an executable script of the",
    "companion repository northern-chamois-sdm."),
  clean = paste(
    "Every listing is a condensed excerpt of an executable script of the companion repository",
    "northern-chamois-sdm.")
)

TEXT_EDITS <- list(
  "2" = list(
    list(type = "replace",
         old = "without establishing the precise historical treatment of MOD44B quality flags during preprocessing.",
         new = paste("and the masking rule of the preprocessing code (values 0-100 retained before area-weighted",
                     "aggregation) reproduced all 21 archived annual tree-cover layers exactly when re-executed",
                     "on the 42 HDF files (repository script R/00_environmental_predictors.R).")),
    list(type = "append",
         text = paste(" The helper functions used in the listings are defined in R/functions/ of the companion",
                      "repository and documented in docs/functions.md; run_pipeline.R executes scripts",
                      "R/00-R/17 in order and records every check in outputs/verification/."))),
  "3" = list(
    list(type = "replace",
         old = "This verification remains distinct from complete reproduction of the preprocessing workflow from the original source data.",
         new = REFIT_SENTENCE)),
  "7" = list(
    list(type = "replace", old = "verbatim excerpt; console log, lines 1280–2578",
         new = "condensed from R/01_occurrence_screening.R and R/03_background_and_spatial_folds.R")),
  "9" = list(
    list(type = "append",
         text = paste(" Re-running the procedure (R/03_background_and_spatial_folds.R; blockCV 4.0-1, sf 1.1-3)",
                      "regenerated the archived background sample and the archived fold assignment identically."))),
  "13" = list(list(type = "append", text = " (condensed from R/02_multiscale_roughness.R)")),
  "16" = list(
    list(type = "append",
         text = paste(" In the companion repository, Sq recomputed from the archived block moments matches the",
                      "archived 1-, 3-, 5- and 9-km surfaces to within 3.1 × 10⁻⁵ m, and direct plane",
                      "fits agree with the moment algebra to within 10⁻⁶ m. The 100-m DEM file now in the",
                      "archive was rewritten on 22 November 2026, after the roughness surfaces had been derived",
                      "(15 November 2026); direct fits on that file differ from the archived surfaces by up to",
                      "0.17 m in the 60 sampled windows (mean absolute difference 0.03-0.08 m at the 12,705",
                      "modelling cells). The value of 1.47 × 10⁻⁵ m therefore refers to the earlier",
                      "DEM state; the modelling inputs are unaffected because they were extracted from the",
                      "archived roughness surfaces."))),
  "19" = list(
    list(type = "replace", old = "which requires the helper functions defined in the companion code archive.",
         new = paste("which uses the helper functions defined in R/functions/models.R of the companion repository.",
                     BENCHMARK_REFIT_SENTENCE))),
  "20" = list(list(type = "append", text = " (condensed from R/05_benchmark_models.R)")),
  "25" = list(list(type = "append", text = " (condensed from R/05_benchmark_models.R)")),
  "30" = list(
    list(type = "append",
         text = paste(" Figure 8 is based on 20 repetitions per predictor and fold (2,100 evaluations);",
                      "repetitions 1-3 are identical to an earlier three-repetition run. The grouped",
                      "permutation used three repetitions per fold (45 evaluations)."))),
  "31" = list(list(type = "append", text = " (condensed from R/13_permutation_importance.R)")),
  "36" = list(list(type = "append", text = " (condensed from R/14_marginal_responses.R)")),
  "41" = list(
    list(type = "replace", old = "Listing A .7", new = "Listing A.7"),
    list(type = "append",
         text = " (condensed from R/08_sensitivity_stable_presences.R and R/09_sensitivity_exclusion_buffer.R)")),
  "45" = list(list(type = "append", text = " (condensed from R/15_prediction_maps.R)")),
  "49" = list(
    list(type = "style", style = "NormaleWeb"),
    list(type = "replace_from",
         from = "The supplied companion repository provides read-only verification",
         new = paste("The companion repository recomputes these diagnostics in R/06_gam_diagnostics.R,",
                     "R/07_cv_diagnostics.R and R/10_sensitivity_topographic_controls.R, and compares every",
                     "value reported in the thesis with the regenerated outputs in R/17_thesis_consistency.R."))),
  "51" = list(
    list(type = "replace_from", from = "the supplied entry point is",
         new = "the complete workflow is run by run_pipeline.R (scripts R/00-R/17)."))
)
