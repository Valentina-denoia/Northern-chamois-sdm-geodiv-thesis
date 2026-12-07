# Stage 15 - Alpine prediction maps (Section 2.7; Figures 10-11; Table 8)
#
# Full-data models for scenarios A and C (3 algorithms) are projected over the
# 190,263 complete 1-km cells; C - A differences are summarised (mean signed and
# absolute difference, share of cells with |C - A| > 0.05). The colour limit of
# the Figure 10 difference panels is the 99th percentile of |C - A| pooled over
# the three algorithms. The five fold-wise RF scenario-C models are projected and
# their cell-wise mean and standard deviation (n - 1) summarise between-fold
# variability (Figure 11), overall and by score class, elevation class and
# west-east thirds (tertiles of easting).
# Outputs: outputs/maps/*.tif, outputs/tables/table_8_map_differences.csv,
#          rf_between_fold_*.csv, figure_10_colour_scale.csv and the verification log.

source(file.path("R", "functions", "setup.R"))
source(file.path("R", "functions", "models.R"))
require_packages(c("sdm", "ranger", "mgcv"))
start_stage("15_prediction_maps", "Alpine prediction maps")
terraOptions(progress = 0, memfrac = 0.5)
map_dir <- output_file("maps")
dir.create(map_dir, recursive = TRUE, showWarnings = FALSE)
archived_map_dir <- archive_file("maps_dir")

baseline_raster <- rast(archive_file("baseline_stack"))
predictor_stack <- c(baseline_raster[[BASELINE_PREDICTORS]], rast(archive_file("sq_3km")))
names(predictor_stack) <- c(BASELINE_PREDICTORS, "Sq_detrended_3km")
model_data <- readRDS(output_file("data", "model_dataset.rds"))

full_data_model <- function(algorithm, scenario) {
  archived_path <- file.path(archived_map_dir, sprintf("%s_%s_full_data.rds", algorithm, scenario))
  if (!RUN_OPTIONS$refit_full_data_models) return(load_prediction_model(archived_path, algorithm))
  refit_path <- output_file("models", "full_data", sprintf("%s_%s_full_data.rds", algorithm, scenario))
  model <- cached_rds(refit_path, function() {
    if (algorithm == "RF") fit_rf_model(model_data, SCENARIOS[[scenario]], PARAMS$seed)
    else fit_sdm_model(model_data, SCENARIOS[[scenario]], algorithm)
  })
  if (algorithm == "RF") model else sdm_fitted_object(model)
}
prediction_function <- function(algorithm) {
  function(model, data, ...) predict_scores(model, algorithm, data)
}
project_model <- function(model, algorithm, predictors, path) {
  if (file.exists(path) && !RUN_OPTIONS$recompute_prediction_maps) return(rast(path))
  terra::predict(predictor_stack[[predictors]], model, fun = prediction_function(algorithm), na.rm = TRUE,
                 filename = path, overwrite = TRUE, wopt = list(gdal = "COMPRESS=LZW"))
}
max_difference <- function(a, b) global(abs(a - b), "max", na.rm = TRUE)[1, 1]

difference_values <- list()
map_summary <- list()
for (algorithm in ALGORITHMS) {
  maps <- list()
  for (scenario in c("A_Baseline", "C_3km")) {
    path <- file.path(map_dir, sprintf("%s_%s_full_data.tif", algorithm, scenario))
    maps[[scenario]] <- project_model(full_data_model(algorithm, scenario), algorithm, SCENARIOS[[scenario]], path)
    archived <- rast(file.path(archived_map_dir, sprintf("%s_%s_full_data.tif", algorithm, scenario)))
    verify(sprintf("%s %s map equals archived map", algorithm, scenario), 0, max_difference(maps[[scenario]], archived),
           tolerance = 1e-6)
  }
  difference <- maps$C_3km - maps$A_Baseline
  writeRaster(difference, file.path(map_dir, sprintf("%s_C_minus_A.tif", algorithm)), overwrite = TRUE)
  values_diff <- values(difference, mat = FALSE)
  values_diff <- values_diff[is.finite(values_diff)]
  difference_values[[algorithm]] <- values_diff
  map_summary[[algorithm]] <- data.table(algorithm = algorithm, cells = length(values_diff),
                                         mean_delta = mean(values_diff), mean_absolute_delta = mean(abs(values_diff)),
                                         share_absolute_delta_gt_005 = mean(abs(values_diff) > PARAMS$difference_threshold))
}
map_summary <- rbindlist(map_summary)
fwrite(map_summary, output_file("tables", "table_8_map_differences.csv"))
archived_summary <- read_archive_table("map_statistics")
verify("Table 8 statistics equal archived statistics", 0,
       max(abs(as.matrix(map_summary[, .(mean_delta, mean_absolute_delta, share_absolute_delta_gt_005)]) -
                 as.matrix(archived_summary[match(map_summary$algorithm, algorithm),
                                            .(mean_delta, mean_absolute_delta, fraction_absolute_delta_gt_005)]))),
       tolerance = 1e-8)

pooled <- abs(unlist(difference_values, use.names = FALSE))
colour_limit <- as.numeric(quantile(pooled, PARAMS$figure10_quantile))
colour_scale <- data.table(rule = "99th percentile of |C - A| pooled over algorithms", limit = colour_limit,
                           values_beyond_limit = sum(pooled > colour_limit), finite_values = length(pooled))
fwrite(colour_scale, output_file("tables", "figure_10_colour_scale.csv"))
archived_scale <- read_archive_table("figure10_metadata")
verify("Figure 10 colour limit", archived_scale$Max_abs_display, colour_limit, tolerance = 1e-8)
verify("values beyond the colour limit", c(5708, 570789), c(colour_scale$values_beyond_limit, length(pooled)))

# ---- RF between-fold variability (Figure 11) --------------------------------------
fold_paths <- file.path(map_dir, sprintf("RF_C_3km_CVfold%d.tif", FOLDS))
for (test_fold in FOLDS) {
  model <- readRDS(benchmark_model_file("RF", "C_3km", test_fold))
  fold_map <- project_model(model, "RF", SCENARIOS$C_3km, fold_paths[test_fold])
  verify(sprintf("RF fold %d map equals archived map", test_fold), 0,
         max_difference(fold_map, rast(file.path(archived_map_dir, sprintf("RF_C_3km_CVfold%d.tif", test_fold)))),
         tolerance = 1e-6)
}
fold_stack <- rast(fold_paths)
fold_mean <- app(fold_stack, mean, na.rm = FALSE, filename = file.path(map_dir, "RF_C_3km_CVfold_mean.tif"), overwrite = TRUE)
fold_sd <- app(fold_stack, stats::sd, na.rm = FALSE, filename = file.path(map_dir, "RF_C_3km_CVfold_SD.tif"), overwrite = TRUE)
verify("RF fold SD map equals archived map", 0,
       max_difference(fold_sd, rast(file.path(archived_map_dir, "RF_C_3km_CVfold_SD.tif"))), tolerance = 1e-6)

cells <- which(is.finite(values(fold_mean, mat = FALSE)) & is.finite(values(fold_sd, mat = FALSE)) &
                 is.finite(values(baseline_raster[["Elevation_m"]], mat = FALSE)))
xy <- xyFromCell(fold_mean, cells)
variability <- data.table(cell = cells, easting = xy[, 1], mean_score = values(fold_mean, mat = FALSE)[cells],
                          sd = values(fold_sd, mat = FALSE)[cells],
                          elevation = values(baseline_raster[["Elevation_m"]], mat = FALSE)[cells])
high_threshold <- quantile(variability$sd, 0.95, names = FALSE)
variability[, high_sd := sd >= high_threshold]
global_summary <- variability[, .(cells = .N, mean_sd = mean(sd), median_sd = median(sd),
                                  p95_sd = quantile(sd, 0.95, names = FALSE), max_sd = max(sd),
                                  sd_gt_005_pct = 100 * mean(sd > 0.05), sd_gt_010_pct = 100 * mean(sd > 0.10),
                                  spearman_mean_sd = cor(mean_score, sd, method = "spearman"),
                                  high_sd_with_low_score_pct = 100 * mean(mean_score[high_sd] < 0.20))]
fwrite(global_summary, output_file("tables", "rf_between_fold_sd_global.csv"))
archived_global <- read_archive_table("rf_sd_global")
verify("RF SD global summary equals archived summary", 0,
       max(abs(unlist(global_summary[, .(mean_sd, median_sd, p95_sd, max_sd, sd_gt_010_pct)]) -
                 unlist(archived_global[, .(Mean_SD, Median_SD, P95_SD, Max_SD, SD_gt_010_pct)]))), tolerance = 1e-8)

variability[, score_class := cut(mean_score, c(-Inf, 0.2, 0.4, 0.6, 0.8, Inf),
                                 labels = c("<0.2", "0.2-0.4", "0.4-0.6", "0.6-0.8", ">0.8"))]
variability[, elevation_class := cut(elevation, c(-Inf, 1000, 2000, Inf), labels = c("<1000 m", "1000-2000 m", ">2000 m"))]
variability[, sector := cut(easting, quantile(easting, c(0, 1 / 3, 2 / 3, 1)), include.lowest = TRUE,
                            labels = c("Western third", "Central third", "Eastern third"))]
summarise_group <- function(column) {
  variability[, .(cells = .N, mean_sd = mean(sd), median_sd = median(sd),
                  p95_sd = quantile(sd, 0.95, names = FALSE), high_sd_pct = 100 * mean(high_sd)),
              by = .(group = get(column))][, dimension := column][]
}
groups <- rbindlist(lapply(c("score_class", "elevation_class", "sector"), summarise_group))
fwrite(groups, output_file("tables", "rf_between_fold_sd_groups.csv"))
archived_groups <- read_archive_table("rf_sd_groups")
group_check <- merge(groups[, .(group = as.character(group), cells, mean_sd)],
                     archived_groups[, .(group = Group, archived_cells = Cells, archived_mean_sd = Mean_SD)], by = "group")
verify("RF SD group summaries equal archived values", 0,
       max(abs(c(group_check$cells - group_check$archived_cells, group_check$mean_sd - group_check$archived_mean_sd))),
       tolerance = 1e-8)

fold_values <- values(fold_stack, mat = TRUE)[cells, ]
benchmark <- fread(output_file("tables", "benchmark_metrics_75.csv"))
departures <- data.table(fold = FOLDS,
                         mean_absolute_departure = colMeans(abs(fold_values - variability$mean_score)),
                         p95_absolute_departure = apply(abs(fold_values - variability$mean_score), 2, quantile, 0.95),
                         held_out_auc = benchmark[algorithm == "RF" & scenario == "C_3km"][order(fold), auc])
fwrite(departures, output_file("tables", "rf_between_fold_departures.csv"))
archived_departures <- read_archive_table("rf_sd_departures")
verify("fold departures equal archived values", 0,
       max(abs(departures$mean_absolute_departure - archived_departures$Mean_absolute_departure)), tolerance = 1e-8)

finish_stage()
