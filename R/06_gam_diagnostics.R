# Stage 06 - GAM basis-dimension and concurvity diagnostics (Section 2.5; Appendix B.2)
#
# mgcv::k.check() (subsample 5000, 200 randomisations, set.seed(42 + model index))
# and mgcv::concurvity(full = TRUE) on the 25 archived fold-wise GAMs; smooths
# with k-index < 1 and p < 0.05 are flagged for review. Flagged smooths of
# scenario C fold 2 and scenario E folds 2 and 4 are refitted with k = 20
# (thin-plate, GCV.Cp, other smooths at the default k) to test sensitivity.
# Outputs: outputs/tables/gam_k_check.csv, gam_concurvity.csv, gam_k20_sensitivity.csv
#          and the verification log.

source(file.path("R", "functions", "setup.R"))
source(file.path("R", "functions", "models.R"))
require_packages(c("sdm", "mgcv"))
start_stage("06_gam_diagnostics", "GAM diagnostics")

model_data <- readRDS(output_file("data", "model_dataset.rds"))
k_checks <- list()
concurvity_tables <- list()
model_index <- 0L
for (scenario in names(SCENARIOS)) {
  for (fold in FOLDS) {
    model_index <- model_index + 1L
    gam_model <- load_prediction_model(benchmark_model_file("GAM", scenario, fold), "GAM")
    stopifnot(inherits(gam_model, "gam"), isTRUE(gam_model$converged))
    set.seed(42L + model_index)
    k_result <- mgcv::k.check(gam_model, subsample = 5000, n.rep = 200)
    k_checks[[model_index]] <- data.table(
      scenario = scenario, fold = fold, term = rownames(k_result),
      k_prime = as.numeric(k_result[, "k'"]), edf = as.numeric(k_result[, "edf"]),
      k_index = as.numeric(k_result[, "k-index"]), p_value = as.numeric(k_result[, "p-value"]))
    concurvity_result <- mgcv::concurvity(gam_model, full = TRUE)
    concurvity_tables[[model_index]] <- data.table(
      scenario = scenario, fold = fold, term = colnames(concurvity_result),
      worst = as.numeric(concurvity_result["worst", ]),
      observed = as.numeric(concurvity_result["observed", ]),
      estimate = as.numeric(concurvity_result["estimate", ]))
  }
}
k_checks <- rbindlist(k_checks)
k_checks[, flagged := k_index < 1 & p_value < 0.05]
concurvity_tables <- rbindlist(concurvity_tables)
fwrite(k_checks, output_file("tables", "gam_k_check.csv"))
fwrite(concurvity_tables, output_file("tables", "gam_concurvity.csv"))

archived_k <- read_archive_table("gam_kcheck")
k_compare <- merge(k_checks, archived_k[, .(scenario, fold, term, archived_edf = EDF,
                                             archived_k_index = k_index, archived_p = p_value)],
                   by = c("scenario", "fold", "term"))
verify("smooth terms checked", 170L, nrow(k_checks))
verify("EDF equal archived values", 0, max(abs(k_compare$edf - k_compare$archived_edf)), tolerance = 1e-8)
verify("k-index equal archived values", 0, max(abs(k_compare$k_index - k_compare$archived_k_index)),
       tolerance = 1e-8, required = FALSE, note = "k-index uses a random subsample")
verify("randomisation p-values equal archived values", 0,
       max(abs(k_compare$p_value - k_compare$archived_p)), tolerance = 1e-8, required = FALSE)
verify("smooths flagged for review", 11L, sum(k_checks$flagged))
archived_concurvity <- read_archive_table("gam_concurvity")
c_compare <- merge(concurvity_tables, archived_concurvity, by = c("scenario", "fold", "term"),
                   suffixes = c("", "_archived"))
verify("concurvity equals archived values", 0, max(abs(c_compare$worst - c_compare$worst_archived)),
       tolerance = 1e-8)
worst_c <- concurvity_tables[scenario == "C_3km" & term != "para", .(max_worst = max(worst)), by = term]
fwrite(worst_c, output_file("tables", "gam_concurvity_scenario_C_worst.csv"))

# ---- k = 20 sensitivity for flagged smooths --------------------------------
cases <- data.table(scenario = c("C_3km", "E_9km", "E_9km"), fold = c(2L, 2L, 4L),
                    term = c("Sq_detrended_3km", "BIO12_mm", "BIO12_mm"))
k20_results <- list()
for (i in seq_len(nrow(cases))) {
  original <- load_prediction_model(benchmark_model_file("GAM", cases$scenario[i], cases$fold[i]), "GAM")
  predictors <- all.vars(formula(original))[-1]  # drop the response
  training <- as.data.frame(model_data[fold != cases$fold[i]])
  testing <- as.data.frame(model_data[fold == cases$fold[i]])
  smooth_terms <- vapply(predictors, function(v) {
    sprintf("s(%s, k = %d, bs = 'tp')", v, if (v == cases$term[i]) 20L else -1L)
  }, character(1))
  enlarged <- mgcv::gam(reformulate(smooth_terms, response = "presence"), data = training,
                        family = binomial(link = "logit"), method = "GCV.Cp")
  stopifnot(isTRUE(enlarged$converged))
  label <- paste0("s(", cases$term[i], ")")
  set.seed(100L + i)
  k_enlarged <- mgcv::k.check(enlarged, subsample = 5000, n.rep = 400)
  original_scores <- predict_scores(original, "GAM", testing)
  enlarged_scores <- predict_scores(enlarged, "GAM", testing)
  k20_results[[i]] <- data.table(
    scenario = cases$scenario[i], fold = cases$fold[i], term = cases$term[i],
    edf_original = summary(original)$s.table[label, "edf"],
    edf_k20 = summary(enlarged)$s.table[label, "edf"],
    k_index_k20 = k_enlarged[label, "k-index"], p_value_k20 = k_enlarged[label, "p-value"],
    deviance_explained_original = summary(original)$dev.expl,
    deviance_explained_k20 = summary(enlarged)$dev.expl,
    auc_original = auc_rank(testing$presence, original_scores),
    auc_k20 = auc_rank(testing$presence, enlarged_scores),
    mean_abs_prediction_difference = mean(abs(enlarged_scores - original_scores)),
    max_abs_prediction_difference = max(abs(enlarged_scores - original_scores)))
}
k20_results <- rbindlist(k20_results)
k20_results[, delta_auc := auc_k20 - auc_original]
fwrite(k20_results, output_file("tables", "gam_k20_sensitivity.csv"))
archived_k20 <- read_archive_table("gam_basis_sensitivity")
verify("k = 20 EDF equal archived values", 0,
       max(abs(k20_results$edf_k20 - archived_k20$edf_k20)), tolerance = 1e-6)
verify("k = 20 deviance explained equals archived values", 0,
       max(abs(k20_results$deviance_explained_k20 - archived_k20$deviance_explained_k20)), tolerance = 1e-8)
archived_pred <- read_archive_table("gam_k20_predictive")
verify("scenario C fold 2: AUC original and k = 20", c(archived_pred$AUC_original, archived_pred$AUC_k20),
       unlist(k20_results[1, .(auc_original, auc_k20)]), tolerance = 1e-10)

finish_stage()
