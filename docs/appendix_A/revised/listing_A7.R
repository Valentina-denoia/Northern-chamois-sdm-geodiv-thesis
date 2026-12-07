
# Listing A.7 - Sensitivity analyses with stable presences and 10-km exclusion
# Condensed from R/08_sensitivity_stable_presences.R and R/09_sensitivity_exclusion_buffer.R

library(sf)
stable_records <- read_archive_table("stable_presence_cells")  # archived columns translated to English
stable_ids <- stable_records$cell_id
stable_data <- model_data[presence == 0L | cell_id %in% stable_ids]
stopifnot(sum(stable_data$presence == 1L) == 1880L,
          sum(stable_data$presence == 0L) == 10000L)

spatial_points <- st_as_sf(as.data.frame(model_data[, .(x_3035, y_3035)]),
                           coords = c("x_3035", "y_3035"), crs = 3035)

prepare_subset <- function(kind, fold_number) {
  if (kind == "stable") {
    return(list(training = stable_data[fold != fold_number],
                testing = stable_data[fold == fold_number]))
  }
  train_ids <- which(model_data$fold != fold_number)
  test_ids <- which(model_data$fold == fold_number)
  neighbours <- st_is_within_distance(spatial_points[train_ids, ],
                                        spatial_points[test_ids, ], dist = 10000)
  train_ids <- train_ids[lengths(neighbours) == 0L]
  list(training = model_data[train_ids], testing = model_data[test_ids])
}

# Sensitivity refitting is optional and does not overwrite archived models
run_sensitivity_refit <- FALSE
if (run_sensitivity_refit) {
  combinations <- CJ(kind = c("stable", "buffer_10km"), algorithm = algorithms,
                     scenario = c("A_Baseline", "C_3km"), fold = 1:5)
  combinations <- combinations[!(kind == "buffer_10km" & algorithm == "RF")]
  sensitivity_dir <- output_file("models", "reconstructed_sensitivities")
  dir.create(sensitivity_dir, recursive = TRUE, showWarnings = FALSE)
  sensitivity_results <- vector("list", nrow(combinations))

  for (i in seq_len(nrow(combinations))) {
    kind_i <- combinations$kind[i]
    algorithm_i <- combinations$algorithm[i]
    scenario_i <- combinations$scenario[i]
    fold_i <- combinations$fold[i]
    subsets <- prepare_subset(kind_i, fold_i)
    predictors <- scenarios[[scenario_i]]
    model_path <- file.path(sensitivity_dir,
        sprintf("%s_%s_%s_fold%d.rds", kind_i, algorithm_i, scenario_i, fold_i))

    if (file.exists(model_path)) {
      fitted_model <- readRDS(model_path)
    } else {
      fitted_model <- if (algorithm_i == "RF") {
        fit_rf_model(subsets$training, predictors, seed = 42L + fold_i)
      } else {
        fit_sdm_model(subsets$training, predictors, algorithm_i, subsets$testing)
      }
      saveRDS(fitted_model, model_path)
    }

    evaluation <- if (algorithm_i == "RF") {
      list(observed = subsets$testing$presence,
           predicted = predict_scores(fitted_model, "RF",
                                          subsets$testing[, ..predictors]))
    } else {
      sdm_test_predictions(fitted_model)
    }
    sensitivity_results[[i]] <- data.table(
      kind = kind_i, algorithm = algorithm_i, scenario = scenario_i,
      fold = fold_i, auc = auc_rank(evaluation$observed, evaluation$predicted)
    )
  }

  sensitivity_results <- rbindlist(sensitivity_results)
  stopifnot(nrow(sensitivity_results) == 50L)
  fwrite(sensitivity_results, file.path(sensitivity_dir, "sensitivity_evaluations.csv"))
}
