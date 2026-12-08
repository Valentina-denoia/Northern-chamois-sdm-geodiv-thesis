# Default options for working with archived analytical outputs.
# Recomputations must be enabled explicitly.
# Existing cached objects are not evidence of a new model fit.

RUN_OPTIONS <- list(
  rebuild_climate = FALSE,
  rebuild_native_slope = FALSE,
  rebuild_modis_from_hdf = FALSE,
  rebuild_esa_from_netcdf = FALSE,
  rebuild_moments_from_dem = FALSE,
  n_direct_windows_per_scale = 15L,
  model_engine = "direct",
  sdm_crosscheck_scenarios = character(0),
  refit_benchmark_models = FALSE,
  refit_sensitivity_models = FALSE,
  recompute_permutations = FALSE,
  recompute_marginal_responses = FALSE,
  refit_full_data_models = FALSE,
  recompute_prediction_maps = FALSE
)

for (option in names(RUN_OPTIONS)) {
  value <- Sys.getenv(paste0("CHAMOIS_", toupper(option)), unset = "")

  if (nzchar(value)) {
    if (is.logical(RUN_OPTIONS[[option]])) {
      if (!toupper(value) %in% c("TRUE", "FALSE")) {
        stop("Invalid logical option: ", option)
      }
      RUN_OPTIONS[[option]] <- as.logical(toupper(value))
    } else if (is.numeric(RUN_OPTIONS[[option]])) {
      RUN_OPTIONS[[option]] <- as.integer(value)
    } else {
      RUN_OPTIONS[[option]] <- strsplit(value, ",", fixed = TRUE)[[1]]
    }
  }
}

rm(option, value)
