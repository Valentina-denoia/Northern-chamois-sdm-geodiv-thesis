# Stage 09 - Sensitivity to spatial proximity: 10-km training exclusion
# (Section 2.7; Table 6)
#
# For each test fold, training observations (presences and background) lying
# within 10 km of any test observation are removed before fitting. GLM and GAM
# only (RF was not evaluated under this design): 2 x 2 x 5 = 20 models.
# Outputs: outputs/tables/sensitivity_buffer_10km_by_fold.csv,
#          buffer_10km_training_removals.csv, table_6_buffer_10km.csv and the log.

source(file.path("R", "functions", "setup.R"))
source(file.path("R", "functions", "models.R"))
require_packages(c("sdm", "mgcv", "sf"))
suppressPackageStartupMessages(library(sf))
start_stage("09_buffer_10km", "Sensitivity: 10-km training exclusion")

model_data <- readRDS(output_file("data", "model_dataset.rds"))
points <- st_as_sf(as.data.frame(model_data[, .(x_3035, y_3035)]), coords = c("x_3035", "y_3035"),
                   crs = 3035)

removals <- list()
results <- list()
algorithms <- c("GLM", "GAM")
scenarios <- SCENARIOS[c("A_Baseline", "C_3km")]
cache_dir <- output_file("models", "sensitivity_buffer_10km")
dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)

for (test_fold in FOLDS) {
  train_ids <- which(model_data$fold != test_fold)
  test_ids <- which(model_data$fold == test_fold)
  neighbours <- st_is_within_distance(points[train_ids, ], points[test_ids, ], dist = PARAMS$exclusion_buffer_m)
  kept <- train_ids[lengths(neighbours) == 0L]
  removals[[test_fold]] <- data.table(fold = test_fold, n_training_original = length(train_ids),
                                      n_training = length(kept), n_removed = length(train_ids) - length(kept),
                                      removed_presences = sum(model_data$presence[setdiff(train_ids, kept)] == 1L),
                                      n_test = length(test_ids))
  for (algorithm in algorithms) {
    for (scenario in names(scenarios)) {
      cache <- file.path(cache_dir, sprintf("%s_%s_fold%d.rds", algorithm, scenario, test_fold))
      predictions <- cached_rds(cache, function() {
        archived_model <- file.path(archive_file("buffer_models_dir"),
                                    sprintf("%s_%s_fold%d_buffer10km.rds", algorithm, scenario, test_fold))
        archived_scores <- sdm_test_predictions(readRDS(archived_model))$predicted
        refitted_scores <- if (RUN_OPTIONS$refit_sensitivity_models) {
          sdm_test_predictions(fit_sdm_model(model_data[kept], scenarios[[scenario]], algorithm,
                                             model_data[test_ids]))$predicted
        } else NULL
        list(observed = as.integer(model_data$presence[test_ids]), archived = archived_scores,
             refitted = refitted_scores)
      })
      results[[length(results) + 1L]] <- data.table(
        algorithm = algorithm, scenario = scenario, fold = test_fold, n_training = length(kept),
        auc = auc_rank(predictions$observed, predictions$archived),
        auc_refitted = if (is.null(predictions$refitted)) NA_real_ else
          auc_rank(predictions$observed, predictions$refitted))
    }
  }
}
removals <- rbindlist(removals)
removals[, removed_pct := 100 * n_removed / n_training_original]
results <- rbindlist(results)
fwrite(removals, output_file("tables", "buffer_10km_training_removals.csv"))
fwrite(results, output_file("tables", "sensitivity_buffer_10km_by_fold.csv"))

archived_removals <- read_archive_table("buffer_training_removals")
verify("training rows removed per fold", archived_removals$n_removed, removals$n_removed)
verify("mean training rows removed", 842.6, mean(removals$n_removed), tolerance = 1e-9)
archived <- read_archive_table("buffer_metrics")
check <- merge(results, archived[, .(algorithm, scenario, fold, auc_archived = auc, n_training_archived = n_training)],
               by = c("algorithm", "scenario", "fold"))
verify("models evaluated", 20L, nrow(check))
verify("training sizes equal archived sizes", 0, max(abs(check$n_training - check$n_training_archived)))
verify("AUC from archived models equals archived AUC", 0, max(abs(check$auc - check$auc_archived)),
       tolerance = 1e-10)
if (RUN_OPTIONS$refit_sensitivity_models) {
  verify("refitted AUC equals archived AUC", 0, max(abs(check$auc_refitted - check$auc_archived)),
         tolerance = 1e-10, required = FALSE)
}

paired <- dcast(results, algorithm + fold ~ scenario, value.var = "auc")
paired[, delta_auc := C_3km - A_Baseline]
summary_table <- paired[, .(analysis = "10-km training exclusion", mean_auc_A = mean(A_Baseline),
                            mean_auc_C = mean(C_3km), mean_delta_auc = mean(delta_auc),
                            sd_delta_auc = sd(delta_auc), positive_folds = sum(delta_auc > 0)),
                        by = algorithm]
fwrite(summary_table, output_file("tables", "table_6_buffer_10km.csv"))

finish_stage()
