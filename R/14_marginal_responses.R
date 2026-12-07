# Stage 14 - Marginal responses to 3-km roughness (Section 2.7; Figure 9)
#
# Full-data scenario-C models (fitted to all 12,705 observations; sdm GLM/GAM
# with set.seed(42), ranger RF with seed 42) are evaluated on 400 observed
# predictor profiles sampled with set.seed(42); in each profile Sq_detrended_3km
# is replaced by each of 40 values spanning its 5th-95th percentiles, and the
# mean predicted score is recorded.
# Outputs: outputs/tables/figure_9_marginal_responses.csv, the full-data models
#          in outputs/models/full_data/ (when refitted) and the verification log.

source(file.path("R", "functions", "setup.R"))
source(file.path("R", "functions", "models.R"))
require_packages(c("sdm", "ranger", "mgcv"))
start_stage("14_marginal_responses", "Marginal responses to 3-km roughness")

model_data <- readRDS(output_file("data", "model_dataset.rds"))
predictors <- SCENARIOS$C_3km
full_model_dir <- output_file("models", "full_data")
dir.create(full_model_dir, recursive = TRUE, showWarnings = FALSE)

# Full-data model: archived object, or refitted and cached when requested.
full_data_model <- function(algorithm, scenario) {
  archived_path <- file.path(archive_file("maps_dir"), sprintf("%s_%s_full_data.rds", algorithm, scenario))
  if (!RUN_OPTIONS$refit_full_data_models) return(load_prediction_model(archived_path, algorithm))
  refit_path <- file.path(full_model_dir, sprintf("%s_%s_full_data.rds", algorithm, scenario))
  model <- cached_rds(refit_path, function() {
    if (algorithm == "RF") fit_rf_model(model_data, SCENARIOS[[scenario]], PARAMS$seed)
    else fit_sdm_model(model_data, SCENARIOS[[scenario]], algorithm)
  })
  if (algorithm == "RF") model else sdm_fitted_object(model)
}

set.seed(PARAMS$seed)
profiles <- as.data.frame(model_data[sample.int(nrow(model_data), PARAMS$marginal$n_profiles), ..predictors])
roughness_values <- seq(quantile(model_data$Sq_detrended_3km, PARAMS$marginal$probabilities[1], names = FALSE),
                        quantile(model_data$Sq_detrended_3km, PARAMS$marginal$probabilities[2], names = FALSE),
                        length.out = PARAMS$marginal$n_values)
curves <- rbindlist(lapply(ALGORITHMS, function(algorithm) {
  model <- full_data_model(algorithm, "C_3km")
  mean_scores <- vapply(roughness_values, function(value) {
    modified <- profiles
    modified$Sq_detrended_3km <- value
    mean(predict_scores(model, algorithm, modified))
  }, numeric(1))
  data.table(algorithm = algorithm, Sq_detrended_3km = roughness_values, mean_score = mean_scores)
}))
fwrite(curves, output_file("tables", "figure_9_marginal_responses.csv"))

archived <- read_archive_table("marginal_curves")
check <- merge(curves[, .(i = seq_len(.N), mean_score), by = algorithm],
               archived[, .(i = seq_len(.N), archived = mean_score), by = algorithm],
               by = c("algorithm", "i"))
verify("curve points", 120L, nrow(curves))
verify("roughness grid equals archived grid", 0,
       max(abs(curves$Sq_detrended_3km - archived$Sq_detrended_3km)), tolerance = 1e-4)
verify("mean scores equal archived curves", 0, max(abs(check$mean_score - check$archived)), tolerance = 1e-8)
endpoints <- curves[, .(first = first(mean_score), last = last(mean_score), minimum = min(mean_score),
                        at_minimum = Sq_detrended_3km[which.min(mean_score)]), by = algorithm]
fwrite(endpoints, output_file("tables", "figure_9_marginal_endpoints.csv"))

finish_stage()
