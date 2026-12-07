# Run options. FALSE switches reuse archived intermediate objects (fast
# verification); TRUE switches recompute them and compare with the archive.
# Approximate run times on an 8-core Windows laptop are given in README.md.
# Environment variables of the form CHAMOIS_<OPTION>=TRUE/FALSE override these values.

RUN_OPTIONS <- list(
  # Stage 00 - environmental predictors
  rebuild_climate = TRUE,               # BIO12 from the 252 monthly CHELSA precipitation clips
  rebuild_native_slope = FALSE,         # slope from the native GLO-90 mosaic (large raster)
  rebuild_modis_from_hdf = FALSE,       # annual tree cover from the 42 MOD44B HDF files
  rebuild_esa_from_netcdf = FALSE,      # annual ESA fractions (2010-2020 files only)

  # Stage 02 - roughness
  rebuild_moments_from_dem = FALSE,     # four block moments from the extended 100-m DEM
  n_direct_windows_per_scale = 15L,     # direct least-squares windows checked per scale

  # Stages 05 and 08-12 - models
  model_engine = "direct",              # "direct" (glm / mgcv::gam with sdm's specification) or "sdm"
  sdm_crosscheck_scenarios = "C_3km",   # scenarios refitted with sdm itself in stage 05 (character(0) = none)
  refit_benchmark_models = TRUE,        # refit the 75 fold-wise models and compare
  refit_sensitivity_models = TRUE,      # refit the 290 sensitivity models and compare

  # Stages 13-15 - importance, marginal responses and maps
  recompute_permutations = TRUE,        # 2,100 individual and 45 grouped permutations
  recompute_marginal_responses = TRUE,
  refit_full_data_models = TRUE,        # six full-data models (A and C x three algorithms)
  recompute_prediction_maps = TRUE      # Alpine prediction rasters and RF fold maps
)

for (option in names(RUN_OPTIONS)) {
  value <- Sys.getenv(paste0("CHAMOIS_", toupper(option)), unset = "")
  if (nzchar(value)) RUN_OPTIONS[[option]] <- if (is.logical(RUN_OPTIONS[[option]])) {
    as.logical(value)
  } else if (is.numeric(RUN_OPTIONS[[option]])) {
    as.integer(value)
  } else {
    strsplit(value, ",", fixed = TRUE)[[1]]
  }
}
rm(option, value)
