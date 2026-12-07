# Listing A.3 - Model fitting and spatial evaluation
library(sdm)
library(ranger)
library(ecospat)
# Condensed from R/05_benchmark_models.R; fit_sdm_model(), fit_rf_model(), predict_scores(),
# sdm_test_predictions(), auc_rank() and boyce_index() are defined in R/functions/models.R.
source(file.path("R", "functions", "models.R"))
model_data <- readRDS(output_file("data", "model_dataset.rds"))
algorithms <- c("GLM", "GAM", "RF")

baseline_predictors <- c("Elevation_m", "Slope_deg", "BIO12_mm",
                           "TreeCover_pct", "Grassland_pct", "BareSparse_pct")
scenarios <- list(
  A_Baseline = baseline_predictors,
  B_1km = c(baseline_predictors, "Sq_detrended_1km"),
  C_3km = c(baseline_predictors, "Sq_detrended_3km"),
  D_5km = c(baseline_predictors, "Sq_detrended_5km"),
  E_9km = c(baseline_predictors, "Sq_detrended_9km")
)

# Refit only when independent reconstruction is required
run_model_refit <- FALSE
if (run_model_refit) {
  combinations <- CJ(algorithm = algorithms, scenario = names(scenarios), fold = 1:5)
  model_dir <- output_file("models", "reconstructed_models")
  dir.create(model_dir, recursive = TRUE, showWarnings = FALSE)
  evaluation_results <- vector("list", nrow(combinations))

  for (i in seq_len(nrow(combinations))) {
    algorithm_i <- combinations$algorithm[i]
      scenario_i <- combinations$scenario[i]
      fold_i <- combinations$fold[i]
    predictors <- scenarios[[scenario_i]]
    training <- model_data[model_data$fold != fold_i]
    testing <- model_data[model_data$fold == fold_i]
    model_path <- file.path(model_dir, sprintf("%s_%s_fold%d.rds", algorithm_i, scenario_i, fold_i))

    if (file.exists(model_path)) {
      fitted_model <- readRDS(model_path)
    } else {
      fitted_model <- if (algorithm_i == "RF") {
        fit_rf_model(training, predictors, seed = 42L + fold_i)
      } else {
        fit_sdm_model(training, predictors, algorithm_i, testing)
      }
      saveRDS(fitted_model, model_path)
    }

    evaluation <- if (algorithm_i == "RF") {
      list(observed = testing$presence,
           predicted = predict_scores(fitted_model, "RF", testing[, ..predictors]))
    } else {
      sdm_test_predictions(fitted_model)
    }

    evaluation_results[[i]] <- data.table(
      algorithm = algorithm_i, scenario = scenario_i, fold = fold_i,
        auc = auc_rank(evaluation$observed, evaluation$predicted),
      cbi = boyce_index(evaluation$observed, evaluation$predicted)$value
    )
  }

  evaluation_results <- rbindlist(evaluation_results)
  stopifnot(nrow(evaluation_results) == 75L)
  fwrite(evaluation_results, file.path(model_dir, "reconstructed_model_evaluations.csv"))
}
