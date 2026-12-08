# Stage 11 - Sensitivity to the background sample (Section 2.7; Table C.7)
#
# Five alternative samples of 10,000 background cells are drawn from the same
# 187,558-cell pool with seeds 1043-1047. The 2,705 presences keep their folds;
# background cells are assigned to folds with the archived 100-km blocks
# (blockCV::cv_spatial(selection = "predefined")). GLM, GAM and RF are fitted for
# scenarios A and C: 5 replicates x 3 algorithms x 2 scenarios x 5 folds = 150 models.
# Outputs: outputs/tables/sensitivity_background_by_fold.csv,
#          table_C7_background_replicates.csv and the verification log.

source(file.path("R", "functions", "setup.R"))
source(file.path("R", "functions", "models.R"))
require_packages(c("sdm", "ranger", "mgcv", "sf", "blockCV"))
suppressPackageStartupMessages(library(sf))
start_stage("11_background_replicates", "Sensitivity: alternative background samples")

model_data <- readRDS(output_file("data", "model_dataset.rds"))
baseline_raster <- rast(archive_file("baseline_stack"))
predictor_values <- cbind(values(baseline_raster[[BASELINE_PREDICTORS]], mat = TRUE),
                          values(rast(archive_file("sq_3km")), mat = TRUE))
valid_ids <- which(rowSums(is.finite(predictor_values)) == ncol(predictor_values))
background_pool <- setdiff(valid_ids, model_data[presence == 1L, cell_id])
verify("background pool", 187558L, length(background_pool))

blocks <- readRDS(archive_file("cv_object"))$blocks
blocks$folds <- as.integer(blocks$folds)
assign_fixed_folds <- function(data) {
  points <- st_as_sf(as.data.frame(data[, .(x_3035, y_3035, presence)]), coords = c("x_3035", "y_3035"),
                     crs = 3035, remove = FALSE)
  stopifnot(all(lengths(st_intersects(points, blocks)) > 0L))
  as.integer(blockCV::cv_spatial(x = points, column = "presence", k = PARAMS$cv$k, hexagon = FALSE,
                                 selection = "predefined", user_blocks = blocks, folds_column = "folds",
                                 seed = PARAMS$seed, plot = FALSE, report = FALSE, progress = FALSE)$folds_ids)
}
verify("predefined blocks reproduce the original folds", TRUE,
       identical(assign_fixed_folds(model_data), as.integer(model_data$fold)))

background_dir <- archive_file("background_dir")
results <- list()
for (i in seq_along(PARAMS$background_replicate_seeds)) {
  replicate_id <- sprintf("BG_%02d", i)
  set.seed(PARAMS$background_replicate_seeds[i])
  background_ids <- sample(background_pool, size = PARAMS$n_background, replace = FALSE)
  archived_ids <- read_archive_file_table(file.path(background_dir, paste0(replicate_id, "_background_ids.csv")))
  verify(sprintf("%s background cells equal archived sample", replicate_id), TRUE,
         identical(as.integer(background_ids), as.integer(archived_ids$cell_id)))
  replicate_data <- translate_columns(readRDS(file.path(background_dir, paste0(replicate_id, "_dataset.rds"))))
  verify(sprintf("%s fold assignment reproduced with the archived blocks", replicate_id), TRUE,
         identical(assign_fixed_folds(replicate_data), as.integer(replicate_data$fold)))
  verify(sprintf("%s background overlap with the original sample", replicate_id),
         TRUE, length(intersect(background_ids, model_data[presence == 0L, cell_id])) < PARAMS$n_background)
  results[[i]] <- run_fold_experiment(replicate_id, replicate_data, SCENARIOS[c("A_Baseline", "C_3km")],
                                      ALGORITHMS, output_file("models", "sensitivity_background"),
                                      refit = RUN_OPTIONS$refit_sensitivity_models)
  log_message("  ", replicate_id, " completed")
}
results <- rbindlist(results)
results[, auc := auc_refitted]
fwrite(results, output_file("tables", "sensitivity_background_by_fold.csv"))

paired <- paired_c_minus_a(results, "auc")
archived <- read_archive_table("background_paired_auc")[experiment != "Original_seed42"]
check <- merge(paired, archived[, .(experiment, algorithm, fold, archived_A = A_Baseline, archived_C = C_3km)],
               by = c("experiment", "algorithm", "fold"))
verify("models evaluated", 150L, nrow(results))
verify("AUC equals archived AUC (scenario A and C)", 0,
       max(abs(c(check$A_Baseline - check$archived_A, check$C_3km - check$archived_C))), tolerance = 1e-10)

replicate_means <- paired[, .(mean_delta_auc = mean(delta_auc)), by = .(experiment, algorithm)]
table_c7 <- replicate_means[, .(mean_delta_auc = mean(mean_delta_auc), sd_between_replicates = sd(mean_delta_auc),
                                min_replicate = min(mean_delta_auc), max_replicate = max(mean_delta_auc),
                                positive_replicates = sum(mean_delta_auc > 0)), by = algorithm]
table_c7 <- merge(table_c7, paired[, .(positive_fold_comparisons = sum(delta_auc > 0), comparisons = .N),
                                   by = algorithm], by = "algorithm")
fwrite(replicate_means, output_file("tables", "sensitivity_background_replicate_means.csv"))
fwrite(table_c7, output_file("tables", "table_C7_background_replicates.csv"))

finish_stage()
