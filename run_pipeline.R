# Run the complete workflow in its execution order.
#
# Usage (from the repository root):
#   Rscript run_pipeline.R            # all stages, 00 to 17
#   Rscript run_pipeline.R 05 08 13   # selected stages only
#
# Each stage writes its outputs to outputs/ and its checks to
# outputs/verification/<stage>_checks.csv, and stops if a required check fails.
# Stages reuse cached intermediate files (outputs/models/...), so an interrupted
# run resumes where it stopped. Options are set in config/run_options.R.

stages <- c(
  "00" = "R/00_environmental_predictors.R",
  "01" = "R/01_occurrence_screening.R",
  "02" = "R/02_multiscale_roughness.R",
  "03" = "R/03_background_and_spatial_folds.R",
  "04" = "R/04_modelling_dataset_and_collinearity.R",
  "05" = "R/05_benchmark_models.R",
  "06" = "R/06_gam_diagnostics.R",
  "07" = "R/07_cv_diagnostics.R",
  "08" = "R/08_sensitivity_stable_presences.R",
  "09" = "R/09_sensitivity_exclusion_buffer.R",
  "10" = "R/10_sensitivity_topographic_controls.R",
  "11" = "R/11_sensitivity_background_replicates.R",
  "12" = "R/12_sensitivity_spatial_partitions.R",
  "13" = "R/13_permutation_importance.R",
  "14" = "R/14_marginal_responses.R",
  "15" = "R/15_prediction_maps.R",
  "16" = "R/16_figures.R",
  "17" = "R/17_thesis_consistency.R"
)

if (!file.exists(file.path("config", "parameters.R"))) {
  stop("Run this script from the repository root (the folder containing config/ and R/).")
}
requested <- commandArgs(trailingOnly = TRUE)

if (length(requested) == 0L) {
  stop("Specify the stages explicitly. Use stage 17 for thesis consistency checks.")
}

if (!all(grepl("^(0?[0-9]|1[0-7])$", requested))) {
  stop("Invalid stage number. Select stages between 00 and 17.")
}

selected <- unique(sprintf("%02d", as.integer(requested)))

if (any(selected != "17") &&
    !identical(Sys.getenv("CHAMOIS_ALLOW_RECOMPUTE"), "TRUE")) {
  stop("Analytical execution is disabled by default. Use a separate working copy and explicitly enable recomputation.")
}

dir.create(file.path("outputs", "logs"), recursive = TRUE, showWarnings = FALSE)
timings <- data.frame(stage = character(), script = character(), minutes = numeric())
for (id in selected) {
  started <- Sys.time()
  message("\n========== Stage ", id, ": ", stages[[id]], " ==========")
  # Each stage runs in a fresh environment so that no object leaks between stages.
  sys.source(stages[[id]], envir = new.env(parent = globalenv()), chdir = FALSE)
  timings[nrow(timings) + 1L, ] <- list(id, stages[[id]], as.numeric(difftime(Sys.time(), started, units = "mins")))
}
timing_file <- paste0(
  "pipeline_timings_",
  format(Sys.time(), "%Y%m%d_%H%M%S"),
  ".csv"
)

write.csv(timings, file.path("outputs", "logs", timing_file), row.names = FALSE)
message("\nCompleted stages: ", paste(selected, collapse = " "))
