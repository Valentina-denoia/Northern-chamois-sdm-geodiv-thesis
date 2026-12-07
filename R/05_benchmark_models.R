# Stage 05 - Benchmark: 3 algorithms x 5 scenarios x 5 spatial folds = 75 models
# (Sections 2.5-2.6; Table 5; Tables C.2-C.3; Figure 7)
#
# For every combination the archived model is loaded and its held-out AUC and
# Continuous Boyce Index are recomputed without refitting. When
# RUN_OPTIONS$refit_benchmark_models is TRUE the model is also refitted from the
# modelling dataset (sdm GLM/GAM with set.seed(42); ranger RF with seed 42 + fold)
# and its held-out predictions are compared with those of the archived model.
# Outputs: outputs/tables/benchmark_metrics_75.csv, table_5_auc_summary.csv,
#          table_C2_paired_delta_auc.csv, table_C3_paired_delta_cbi.csv,
#          outputs/models/benchmark_predictions/*.rds and the verification log.

source(file.path("R", "functions", "setup.R"))
source(file.path("R", "functions", "models.R"))
require_packages(c("sdm", "ranger", "ecospat", "mgcv"))
start_stage("05_benchmark", "Benchmark of 75 fold-wise models")

model_data <- readRDS(output_file("data", "model_dataset.rds"))
archived_metrics <- read_archive_table("metrics_75")
prediction_dir <- output_file("models", "benchmark_predictions")
dir.create(prediction_dir, recursive = TRUE, showWarnings = FALSE)

combinations <- CJ(algorithm = ALGORITHMS, scenario = names(SCENARIOS), fold = FOLDS, sorted = FALSE)
results <- vector("list", nrow(combinations))

for (i in seq_len(nrow(combinations))) {
  algorithm <- combinations$algorithm[i]
  scenario <- combinations$scenario[i]
  fold <- combinations$fold[i]
  predictors <- SCENARIOS[[scenario]]
  training <- model_data[fold != combinations$fold[i]]
  testing <- model_data[fold == combinations$fold[i]]
  cache <- file.path(prediction_dir, sprintf("%s_%s_fold%d.rds", algorithm, scenario, fold))

  predictions <- cached_rds(cache, function() {
    archived_model <- readRDS(benchmark_model_file(algorithm, scenario, fold))
    archived_scores <- if (algorithm == "RF") {
      predict_scores(archived_model, "RF", testing[, ..predictors])
    } else {
      stored <- sdm_test_predictions(archived_model)
      stopifnot(identical(stored$observed, as.integer(testing$presence)))
      stored$predicted
    }
    refitted_scores <- NA_real_
    sdm_scores <- NA_real_
    if (RUN_OPTIONS$refit_benchmark_models) {
      refitted <- fit_model(algorithm, training, predictors, testing, fold)
      refitted_scores <- if (algorithm == "RF") {
        predict_scores(refitted, "RF", testing[, ..predictors])
      } else {
        sdm_test_predictions(refitted)$predicted
      }
      rm(refitted)
      # Cross-check with sdm itself for the selected scenarios.
      if (algorithm != "RF" && scenario %in% RUN_OPTIONS$sdm_crosscheck_scenarios) {
        sdm_scores <- sdm_test_predictions(fit_sdm_model(training, predictors, algorithm, testing,
                                                         engine = "sdm"))$predicted
      }
    }
    list(observed = as.integer(testing$presence), archived = archived_scores,
         refitted = refitted_scores, refitted_sdm = sdm_scores)
  })

  metrics <- evaluate_scores(predictions$observed, predictions$archived)
  metrics[, `:=`(algorithm = algorithm, scenario = scenario, fold = fold)]
  if (length(predictions$refitted) == length(predictions$observed)) {
    metrics[, `:=`(auc_refitted = auc_rank(predictions$observed, predictions$refitted),
                   max_abs_prediction_difference = max(abs(predictions$refitted - predictions$archived)))]
  }
  if (length(predictions$refitted_sdm) == length(predictions$observed)) {
    metrics[, `:=`(auc_refitted_sdm = auc_rank(predictions$observed, predictions$refitted_sdm),
                   max_abs_difference_sdm = max(abs(predictions$refitted_sdm - predictions$archived)))]
  }
  results[[i]] <- metrics
  if (i %% 15L == 0L) log_message("  evaluated ", i, " of ", nrow(combinations), " models")
}

metrics <- rbindlist(results, fill = TRUE)
setcolorder(metrics, c("algorithm", "scenario", "fold"))
check <- merge(metrics, archived_metrics[, .(algorithm, scenario, fold, auc_archived = auc,
                                             cbi_archived = cbi)],
               by = c("algorithm", "scenario", "fold"))
verify("models evaluated", 75L, nrow(check))
verify("maximum |AUC recomputed from archived models - archived AUC|", 0,
       max(abs(check$auc - check$auc_archived)), tolerance = 1e-12)
verify("maximum |CBI recomputed - archived CBI|", 0,
       max(abs(check$cbi - check$cbi_archived)), tolerance = 1e-12)
if ("auc_refitted" %in% names(check)) {
  for (algorithm_i in ALGORITHMS) {
    subset <- check[algorithm == algorithm_i]
    verify(sprintf("%s refitted (%s engine): maximum |AUC refit - archived AUC|", algorithm_i,
                   if (algorithm_i == "RF") "ranger" else RUN_OPTIONS$model_engine), 0,
           max(abs(subset$auc_refitted - subset$auc_archived)), tolerance = 1e-10,
           required = FALSE,
           note = sprintf("maximum prediction difference %.3g",
                          max(subset$max_abs_prediction_difference)))
  }
}
if ("auc_refitted_sdm" %in% names(check)) {
  crosscheck <- check[is.finite(auc_refitted_sdm)]
  verify(sprintf("sdm engine cross-check (%d models): maximum |AUC refit - archived AUC|", nrow(crosscheck)), 0,
         max(abs(crosscheck$auc_refitted_sdm - crosscheck$auc_archived)), tolerance = 1e-10, required = FALSE,
         note = sprintf("maximum prediction difference %.3g", max(crosscheck$max_abs_difference_sdm)))
}
fwrite(metrics, output_file("tables", "benchmark_metrics_75.csv"))

# ---- Table 5: mean AUC +- SD and paired differences --------------------------
auc_summary <- metrics[, .(mean_auc = mean(auc), sd_auc = sd(auc), mean_cbi = mean(cbi)),
                       by = .(algorithm, scenario)]
paired_auc <- paired_differences(metrics, "auc")
paired_summary <- summarise_paired(paired_auc)
table_5 <- merge(auc_summary, paired_summary[, .(algorithm, scenario, mean_delta_auc = mean_delta,
                                                  sd_delta_auc = sd_delta, positive_folds)],
                 by = c("algorithm", "scenario"), all.x = TRUE)
table_5[, algorithm := factor(algorithm, ALGORITHMS)]
setorder(table_5, algorithm, scenario)
fwrite(table_5, output_file("tables", "table_5_auc_summary.csv"))
fwrite(paired_summary, output_file("tables", "table_C2_paired_delta_auc.csv"))
fwrite(paired_auc[, .(algorithm, scenario, fold, auc, auc_baseline = baseline_value, delta_auc = delta)],
       output_file("tables", "figure_7_paired_delta_auc_by_fold.csv"))

paired_cbi <- paired_differences(metrics, "cbi")[scenario == "C_3km"]
cbi_summary <- paired_cbi[, .(mean_cbi_A = mean(baseline_value), mean_cbi_C = mean(cbi),
                              mean_delta_cbi = mean(delta), sd_delta_cbi = sd(delta),
                              positive_folds = sum(delta > 0), finite_pairs = sum(is.finite(delta))),
                          by = algorithm]
fwrite(cbi_summary, output_file("tables", "table_C3_paired_delta_cbi.csv"))
verify("finite CBI values", 75L, sum(is.finite(metrics$cbi)))

finish_stage()
