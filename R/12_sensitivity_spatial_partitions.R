# Stage 12 - Sensitivity to the spatial partition (Section 2.7; Table C.8)
#
# The 12,705 observations are re-partitioned with 70-km and 120-km hexagonal
# blocks (all other cv_spatial() settings as for the 100-km design, seed 42).
# GLM, GAM and RF are fitted for scenarios A and C:
# 2 block sizes x 3 algorithms x 2 scenarios x 5 folds = 60 models.
# The 100-km results come from the benchmark (stage 05).
# Outputs: outputs/tables/sensitivity_partitions_by_fold.csv,
#          table_C8_spatial_partitions.csv and the verification log.

source(file.path("R", "functions", "setup.R"))
source(file.path("R", "functions", "models.R"))
require_packages(c("sdm", "ranger", "mgcv", "sf", "blockCV"))
suppressPackageStartupMessages(library(sf))
start_stage("12_spatial_partitions", "Sensitivity: alternative spatial partitions")

model_data <- readRDS(output_file("data", "model_dataset.rds"))
baseline_raster <- rast(archive_file("baseline_stack"))
points <- st_as_sf(as.data.frame(model_data[, .(x_3035, y_3035, presence)]), coords = c("x_3035", "y_3035"),
                   crs = 3035, remove = FALSE)
partition_dir <- archive_file("partition_dir")
cv <- PARAMS$cv
results <- list()
fold_counts <- list()
for (size_km in PARAMS$alternative_block_sizes_km) {
  experiment <- sprintf("BLOCK_%03dkm", size_km)
  regenerated <- blockCV::cv_spatial(x = points, column = "presence", r = baseline_raster[[1]], k = cv$k,
                                     size = size_km * 1000, hexagon = cv$hexagon, selection = cv$selection,
                                     iteration = cv$iteration, balance = cv$balance,
                                     presence_bg = cv$presence_bg, seed = PARAMS$seed, plot = FALSE,
                                     report = FALSE, progress = FALSE)
  archived_assignment <- read_archive_file_table(file.path(partition_dir, paste0(experiment, "_fold_assignments.csv")))
  archived_fold <- as.integer(archived_assignment$fold[match(model_data$cell_id, archived_assignment$cell_id)])
  verify(sprintf("%s folds regenerated identically", experiment), TRUE,
         identical(as.integer(regenerated$folds_ids), archived_fold), required = FALSE)
  partition_data <- copy(model_data)
  partition_data[, fold := archived_fold]
  fold_counts[[experiment]] <- partition_data[, .(block_km = size_km, presences = sum(presence == 1L),
                                                  background = sum(presence == 0L)), by = fold][order(fold)]
  results[[experiment]] <- run_fold_experiment(experiment, partition_data, SCENARIOS[c("A_Baseline", "C_3km")],
                                               ALGORITHMS, output_file("models", "sensitivity_partitions"),
                                               refit = RUN_OPTIONS$refit_sensitivity_models
                                          )
  log_message("  ", experiment, " completed")
}
results <- rbindlist(results)
results[, auc := auc_refitted]
fwrite(results, output_file("tables", "sensitivity_partitions_by_fold.csv"))
fwrite(rbindlist(fold_counts), output_file("tables", "sensitivity_partitions_fold_counts.csv"))

paired <- paired_c_minus_a(results, "auc")
archived <- read_archive_table("partition_paired_auc")
check <- merge(paired, archived[, .(experiment, algorithm, fold, archived_A = A_Baseline, archived_C = C_3km)],
               by = c("experiment", "algorithm", "fold"))
verify("models evaluated", 60L, nrow(results))
verify("AUC equals archived AUC (scenario A and C)", 0,
       max(abs(c(check$A_Baseline - check$archived_A, check$C_3km - check$archived_C))), tolerance = 1e-10)

benchmark <- fread(output_file("tables", "benchmark_metrics_75.csv"))[scenario %in% c("A_Baseline", "C_3km")]
benchmark[, experiment := "BLOCK_100km"]
benchmark_paired <- paired_c_minus_a(benchmark, "auc")
all_paired <- rbind(paired, benchmark_paired, fill = TRUE)
table_c8 <- all_paired[, .(folds = .N, mean_auc_A = mean(A_Baseline), mean_auc_C = mean(C_3km),
                           mean_delta_auc = mean(delta_auc), sd_delta_auc = sd(delta_auc),
                           min_delta_auc = min(delta_auc), max_delta_auc = max(delta_auc),
                           positive_folds = sum(delta_auc > 0)), by = .(experiment, algorithm)]
setorder(table_c8, algorithm, experiment)
fwrite(table_c8, output_file("tables", "table_C8_spatial_partitions.csv"))
verify("positive fold comparisons across block sizes", 40L, sum(all_paired$delta_auc > 0))
fwrite(all_paired[delta_auc <= 0], output_file("tables", "sensitivity_partitions_nonpositive_folds.csv"))

finish_stage()
