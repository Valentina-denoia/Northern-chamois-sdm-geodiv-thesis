# Analysis parameters for the northern chamois SDM workflow.
# Every value below is documented in the thesis (Sections 2.1-2.7 and Appendix C)
# and in docs/analytical_pipeline.md. Do not change them to reproduce the thesis.

PARAMS <- list(
  # Spatial framework
  crs_projected = "EPSG:3035",
  grid_resolution_m = 1000,
  dem_resolution_m = 100,
  n_alpine_grid_cells = 190718L,
  n_complete_cells = 190263L,

  # Occurrence screening (Section 2.2, Table 1)
  species_name = "rupicapra rupicapra",
  first_year = 2000L,
  last_year = 2020L,
  max_uncertainty_m = 500,
  uncertainty_thresholds_m = c(250, 500, 1000),
  excluded_issue_flag = "COUNTRY_COORDINATE_MISMATCH",
  expected_records = c(downloaded = 379264L, screened = 25006L, in_domain = 24254L,
                       retained = 24251L, presence_cells = 2705L, stable_cells = 1880L),

  # Background sampling and spatial cross-validation (Sections 2.2.2 and 2.6)
  seed = 42L,
  n_background = 10000L,
  cv = list(k = 5L, size_m = 100000, hexagon = TRUE, selection = "random",
            iteration = 100L, balance = TRUE, presence_bg = TRUE),
  alternative_block_sizes_km = c(70L, 120L),
  background_replicate_seeds = 1043:1047,
  exclusion_buffer_m = 10000,

  # Multiscale detrended roughness (Section 2.4, Table 3)
  roughness_windows_km = c(1L, 3L, 5L, 9L),
  cells_per_km = 10L,

  # Random Forest settings (Table 4)
  rf = list(num_trees = 500L, mtry = 2L, min_node_size = 10L, splitrule = "gini",
            num_threads = 2L),

  # Continuous Boyce Index settings (Section 2.6)
  boyce = list(nclass = 0, window_w = "default", res = 100, rm_duplicate = TRUE,
               method = "spearman"),

  # Permutation importance (Section 2.7, Figure 8)
  permutation = list(repetitions = 20L, grouped_repetitions = 3L,
                     individual_seed_base = 3000L, grouped_seed_base = 8000L,
                     grouped_predictors = c("Slope_deg", "Sq_detrended_3km")),

  # Marginal responses (Figure 9)
  marginal = list(n_profiles = 400L, n_values = 40L, probabilities = c(0.05, 0.95)),

  # Map comparison (Figure 10, Table 8)
  difference_threshold = 0.05,
  figure10_quantile = 0.99,

  # Numerical tolerance used when comparing recomputed and archived values
  tolerance = 1e-8
)

BASELINE_PREDICTORS <- c("Elevation_m", "Slope_deg", "BIO12_mm",
                         "TreeCover_pct", "Grassland_pct", "BareSparse_pct")

SCENARIOS <- list(
  A_Baseline = BASELINE_PREDICTORS,
  B_1km = c(BASELINE_PREDICTORS, "Sq_detrended_1km"),
  C_3km = c(BASELINE_PREDICTORS, "Sq_detrended_3km"),
  D_5km = c(BASELINE_PREDICTORS, "Sq_detrended_5km"),
  E_9km = c(BASELINE_PREDICTORS, "Sq_detrended_9km")
)

TOPOGRAPHIC_CONTROL_SCENARIOS <- list(
  RAW_3km = c(BASELINE_PREDICTORS, "Sq_undetrended_3km"),
  SLOPE_3km = c(BASELINE_PREDICTORS, "Slope_mean_3km")
)

ALGORITHMS <- c("GLM", "GAM", "RF")
FOLDS <- 1:5
