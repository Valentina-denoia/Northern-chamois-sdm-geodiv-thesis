# Stage 08 - Sensitivity to positional uncertainty: geometrically stable presences
# (Section 2.7; Table 6; Table C.1)
#
# Only the 1,880 presence cells whose uncertainty circle lies entirely inside the
# assigned 1-km cell are retained, with all 10,000 background cells and the
# original folds. GLM, GAM and RF are evaluated for scenarios A and C
# (3 x 2 x 5 = 30 models).
# Outputs: outputs/tables/sensitivity_stable_presences_by_fold.csv,
#          table_6_sensitivity.csv (stable rows) and the verification log.

source(file.path("R", "functions", "setup.R"))
source(file.path("R", "functions", "models.R"))
require_packages(c("sdm", "ranger", "mgcv"))
start_stage("08_stable_presences", "Sensitivity: stable presences")

model_data <- readRDS(output_file("data", "model_dataset.rds"))
stable_data <- model_data[presence == 0L | stable_assignment == TRUE]
verify("stable presences", 1880L, sum(stable_data$presence == 1L))
verify("background cells", 10000L, sum(stable_data$presence == 0L))

archived_path <- function(algorithm, scenario, fold) {
  file.path(archive_file("stable_models_dir"), sprintf("%s_%s_fold%d_stabili.rds", algorithm, scenario, fold))
}
results <- run_fold_experiment("stable", stable_data, SCENARIOS[c("A_Baseline", "C_3km")], ALGORITHMS,
                               output_file("models", "sensitivity_stable"), archived_path,
                               refit = RUN_OPTIONS$refit_sensitivity_models)
archived <- read_archive_table("stable_metrics")
check <- merge(results, archived[, .(algorithm, scenario, fold, auc_archived = auc)],
               by = c("algorithm", "scenario", "fold"))
verify("models evaluated", 30L, nrow(check))
verify("AUC from archived models equals archived AUC", 0,
       max(abs(check$auc_archived_model - check$auc_archived)), tolerance = 1e-10)
if (RUN_OPTIONS$refit_sensitivity_models) {
  verify("refitted AUC equals archived AUC", 0, max(abs(check$auc_refitted - check$auc_archived)),
         tolerance = 1e-10, required = FALSE,
         note = sprintf("max prediction difference %.3g", max(check$max_abs_prediction_difference)))
}
results[, auc := auc_archived_model]
fwrite(results, output_file("tables", "sensitivity_stable_presences_by_fold.csv"))

paired <- paired_c_minus_a(results, "auc")
summary_table <- paired[, .(analysis = "Geometrically stable presences", mean_auc_A = mean(A_Baseline),
                            mean_auc_C = mean(C_3km), mean_delta_auc = mean(delta_auc),
                            sd_delta_auc = sd(delta_auc), positive_folds = sum(delta_auc > 0)),
                        by = algorithm]
fwrite(summary_table, output_file("tables", "table_6_stable_presences.csv"))
verify("GLM fold 3 delta AUC (the non-positive fold)", -0.0012, round(paired[algorithm == "GLM" & fold == 3, delta_auc], 4),
       tolerance = 1e-9)

finish_stage()
