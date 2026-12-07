
# Listing A.8 - Full-data predictions and between-fold RF variability
# Condensed from R/15_prediction_maps.R
predictor_stack <- c(rast(archive_file("baseline_stack")), rast(archive_file("sq_3km")))
names(predictor_stack)[7] <- "Sq_detrended_3km"

run_map_reconstruction <- FALSE

if (run_map_reconstruction) {
  map_dir <- output_file("maps", "reconstructed_maps")
  dir.create(map_dir, recursive = TRUE, showWarnings = FALSE)

  for (algorithm_i in algorithms) {
    scenario_maps <- list()

      for (scenario_i in c("A_Baseline", "C_3km")) {
        predictors <- scenarios[[scenario_i]]
        model_path <- file.path(map_dir, sprintf("%s_%s_model.rds", algorithm_i, scenario_i))
      raster_path <- file.path(map_dir, sprintf("%s_%s_prediction.tif", algorithm_i, scenario_i))

      if (file.exists(model_path)) {
        archived_model <- readRDS(model_path)
      } else {
        archived_model <- if (algorithm_i == "RF") {
          fit_rf_model(model_data, predictors, seed = 42L)
        } else {
          fit_sdm_model(model_data, predictors, algorithm_i)
        }
        saveRDS(archived_model, model_path)
      }

      fitted_model <- if (algorithm_i == "RF") archived_model else sdm_fitted_object(archived_model)

      if (!file.exists(raster_path)) {
          terra::predict(predictor_stack[[predictors]], fitted_model,
          fun = function(model, values) predict_scores(model, algorithm_i, values),
          na.rm = TRUE, filename = raster_path, overwrite = FALSE)
      }
        scenario_maps[[scenario_i]] <- rast(raster_path)
      }

      raster_a <- scenario_maps[["A_Baseline"]]
      raster_c <- scenario_maps[["C_3km"]]
      stopifnot(isTRUE(compareGeom(raster_a, raster_c, stopOnError = FALSE)))
      common_cells <- !is.na(raster_a) & !is.na(raster_c)
      difference_raster <- ifel(common_cells, raster_c - raster_a, NA)
      difference_path <- file.path(map_dir, sprintf("%s_C_minus_A.tif", algorithm_i))
    if (!file.exists(difference_path)) writeRaster(difference_raster, difference_path)
  }

  rf_predictors <- scenarios[["C_3km"]]
  rf_fold_paths <- file.path(map_dir, sprintf("RF_C_3km_fold%d.tif", 1:5))

  for (fold_i in 1:5) {
    rf_model <- readRDS(benchmark_model_file("RF", "C_3km", fold_i))
    if (!file.exists(rf_fold_paths[fold_i])) {
        terra::predict(predictor_stack[[rf_predictors]], rf_model,
        fun = function(model, values) predict_scores(model, "RF", values),
        na.rm = TRUE, filename = rf_fold_paths[fold_i], overwrite = FALSE)
    }
  }

  rf_fold_stack <- rast(rf_fold_paths)
  mean_path <- file.path(map_dir, "RF_C_3km_fold_mean.tif")
  sd_path <- file.path(map_dir, "RF_C_3km_fold_sd.tif")
  if (!file.exists(mean_path)) app(rf_fold_stack, mean, na.rm = FALSE, filename = mean_path)
  if (!file.exists(sd_path)) app(rf_fold_stack, stats::sd, na.rm = FALSE, filename = sd_path)
}
