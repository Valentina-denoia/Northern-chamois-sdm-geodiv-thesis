# Stage 13 - Permutation importance under scenario C (Section 2.7; Figure 8)
#
# Within each held-out fold, each of the seven predictors is permuted 20 times
# (set.seed(3000 + 100 * fold + 10 * predictor index + repetition)) and the
# decrease in AUC relative to the unpermuted predictions is recorded
# (3 algorithms x 5 folds x 7 predictors x 20 = 2,100 evaluations). Slope and
# 3-km roughness are also permuted jointly with a shared row order
# (set.seed(8000 + 100 * fold + repetition); 3 repetitions; 45 evaluations).
# Fold means are summarised across the five folds (mean +- SD).
# Outputs: outputs/tables/permutation_importance_individual.csv,
#          permutation_importance_grouped.csv, figure_8_importance_summary.csv, log.

source(file.path("R", "functions", "setup.R"))
source(file.path("R", "functions", "models.R"))
require_packages(c("sdm", "ranger", "mgcv"))
start_stage("13_permutation_importance", "Permutation importance")

model_data <- readRDS(output_file("data", "model_dataset.rds"))
predictors <- SCENARIOS$C_3km
settings <- PARAMS$permutation
cache_file <- output_file("models", "permutation_importance.rds")

compute_permutations <- function() {
  individual <- list()
  grouped <- list()
  for (algorithm in ALGORITHMS) {
    for (test_fold in FOLDS) {
      model <- load_prediction_model(benchmark_model_file(algorithm, "C_3km", test_fold), algorithm)
      testing <- model_data[fold == test_fold]
      original <- as.data.frame(testing)[, predictors]
      observed <- testing$presence
      reference_auc <- auc_rank(observed, predict_scores(model, algorithm, original))
      for (j in seq_along(predictors)) {
        for (r in seq_len(settings$repetitions)) {
          set.seed(settings$individual_seed_base + test_fold * 100L + j * 10L + r)
          permuted <- original
          permuted[[predictors[j]]] <- original[[predictors[j]]][sample.int(nrow(original))]
          individual[[length(individual) + 1L]] <- data.table(
            algorithm = algorithm, fold = test_fold, predictor = predictors[j], repetition = r,
            delta_auc = reference_auc - auc_rank(observed, predict_scores(model, algorithm, permuted)))
        }
      }
      for (r in seq_len(settings$grouped_repetitions)) {
        set.seed(settings$grouped_seed_base + test_fold * 100L + r)
        rows <- sample.int(nrow(original))
        permuted <- original
        permuted[, settings$grouped_predictors] <- original[rows, settings$grouped_predictors]
        grouped[[length(grouped) + 1L]] <- data.table(
          algorithm = algorithm, fold = test_fold, repetition = r,
          delta_auc_group = reference_auc - auc_rank(observed, predict_scores(model, algorithm, permuted)))
      }
      log_message("  ", algorithm, " fold ", test_fold, " done")
    }
  }
  list(individual = rbindlist(individual), grouped = rbindlist(grouped))
}

permutation_provenance <- if (!RUN_OPTIONS$recompute_permutations) {
  "REUSED_FROM_ARCHIVE"
} else if (file.exists(cache_file)) {
  "REUSED_FROM_CACHE"
} else {
  "RECOMPUTED"
}
permutations <- if (RUN_OPTIONS$recompute_permutations) cached_rds(cache_file, compute_permutations) else {
  list(individual = read_archive_table("importance_20rep")[, .(algorithm, fold, predictor, repetition, delta_auc)],
       grouped = read_archive_table("importance_grouped"))
}
individual <- permutations$individual
grouped <- permutations$grouped
fwrite(individual, output_file("tables", "permutation_importance_individual.csv"))
fwrite(grouped, output_file("tables", "permutation_importance_grouped.csv"))

archived_20 <- read_archive_table("importance_20rep")
check <- merge(individual, archived_20[, .(algorithm, fold, predictor, repetition, archived = delta_auc)],
               by = c("algorithm", "fold", "predictor", "repetition"))
verify("individual permutations", 2100L, nrow(individual))
verify("Individual permutation effects agree with archived values", 0,
       max(abs(check$delta_auc - check$archived)),
       tolerance = 1e-12,
       note = permutation_provenance)
archived_3 <- read_archive_table("importance_3rep")
check_3 <- merge(individual, archived_3[, .(algorithm, fold, predictor, repetition, archived = delta_auc)],
                 by = c("algorithm", "fold", "predictor", "repetition"))
verify("repetitions 1-3 equal the three-repetition analysis", 0, max(abs(check_3$delta_auc - check_3$archived)),
       tolerance = 1e-12)
archived_grouped <- read_archive_table("importance_grouped")
check_g <- merge(grouped, archived_grouped[, .(algorithm, fold, repetition, archived = delta_auc_group)],
                 by = c("algorithm", "fold", "repetition"))
verify("grouped permutations", 45L, nrow(grouped))
verify("Grouped permutation effects agree with archived values", 0,
       max(abs(check_g$delta_auc_group - check_g$archived)),
       tolerance = 1e-12,
       note = permutation_provenance)

fold_means <- individual[, .(fold_importance = mean(delta_auc)), by = .(algorithm, predictor, fold)]
importance <- fold_means[, .(mean_importance = mean(fold_importance), sd_between_folds = sd(fold_importance)),
                         by = .(algorithm, predictor)]
importance[, rank := frank(-mean_importance), by = algorithm]
setorder(importance, algorithm, rank)
fwrite(importance, output_file("tables", "figure_8_importance_summary.csv"))
grouped_summary <- grouped[, .(fold_importance = mean(delta_auc_group)), by = .(algorithm, fold)][
  , .(mean_importance = mean(fold_importance), sd_between_folds = sd(fold_importance)), by = algorithm]
fwrite(grouped_summary, output_file("tables", "permutation_importance_grouped_summary.csv"))

finish_stage()
