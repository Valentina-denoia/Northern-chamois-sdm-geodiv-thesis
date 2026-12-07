# Stage 07 - Spatial cross-validation diagnostics (Section 2.6; Table C.4)
#
# (1) Distance from each held-out presence to the nearest training presence
#     (cell centres, EPSG:3035), summarised by fold; "within d km" uses <= d.
# (2) blockCV::cv_summary(method = "MESS", num_sample = 2000, seed = 42):
#     fold composition, training-test distances and environmental novelty.
# (3) blockCV::cv_spatial_autocor() ranges of the ten predictor layers
#     (num_sample = 2000, set.seed(42)) that informed the 100-km block size.
# Outputs: outputs/tables/table_C4_cv_distances.csv, cv_novelty.csv,
#          cv_autocorrelation_ranges.csv and the verification log.

source(file.path("R", "functions", "setup.R"))
require_packages(c("sf", "blockCV"))
suppressPackageStartupMessages({ library(sf); library(blockCV) })
start_stage("07_cv_diagnostics", "Spatial cross-validation diagnostics")

model_data <- readRDS(output_file("data", "model_dataset.rds"))
presences <- model_data[presence == 1L]

nearest_distances <- rbindlist(lapply(FOLDS, function(k) {
  test <- presences[fold == k]
  train <- presences[fold != k]
  distance_m <- vapply(seq_len(nrow(test)), function(i) {
    sqrt(min((train$x_3035 - test$x_3035[i])^2 + (train$y_3035 - test$y_3035[i])^2))
  }, numeric(1))
  data.table(fold = k, cell_id = test$cell_id, nearest_training_presence_m = distance_m)
}))
distance_summary <- nearest_distances[, .(
  n_test_presences = .N, min_km = min(nearest_training_presence_m) / 1000,
  q1_km = quantile(nearest_training_presence_m, 0.25, names = FALSE) / 1000,
  median_km = median(nearest_training_presence_m) / 1000,
  within_5km_pct = 100 * mean(nearest_training_presence_m <= 5000),
  within_10km_pct = 100 * mean(nearest_training_presence_m <= 10000),
  within_20km_pct = 100 * mean(nearest_training_presence_m <= 20000)), by = fold]
fwrite(nearest_distances, output_file("data", "cv_nearest_training_distances.csv"))
fwrite(nearest_distances[, .(test_presences = .N,
                             within_5km_n = sum(nearest_training_presence_m <= 5000),
                             within_5km_pct = 100 * mean(nearest_training_presence_m <= 5000),
                             within_10km_n = sum(nearest_training_presence_m <= 10000),
                             within_10km_pct = 100 * mean(nearest_training_presence_m <= 10000))],
       output_file("tables", "cv_distance_totals.csv"))

archived_distances <- read_archive_table("cv_distances")
verify("median distances by fold equal archived values", 0,
       max(abs(distance_summary$median_km - archived_distances$median_km)), tolerance = 1e-6)
verify("percentage within 10 km by fold equals archived values", 0,
       max(abs(distance_summary$within_10km_pct - archived_distances$within_10km_pct)), tolerance = 1e-6)
verify("presences within 5 km of a training presence (all folds)", 357L,
       sum(nearest_distances$nearest_training_presence_m <= 5000))
verify("presences within 10 km of a training presence (all folds)", 820L,
       sum(nearest_distances$nearest_training_presence_m <= 10000))

# ---- blockCV diagnostics ------------------------------------------------------
baseline_raster <- rast(archive_file("baseline_stack"))
sq_layers <- c(rast(archive_file("sq_1km"))[[2]], rast(archive_file("sq_3km")),
               rast(archive_file("sq_5km")), rast(archive_file("sq_9km")))
names(sq_layers) <- paste0("Sq_detrended_", PARAMS$roughness_windows_km, "km")
predictor_layers <- c(baseline_raster[[BASELINE_PREDICTORS]], sq_layers)
cv_object <- readRDS(archive_file("cv_object"))
points <- st_as_sf(as.data.frame(model_data[, .(x_3035, y_3035, presence)]),
                   coords = c("x_3035", "y_3035"), crs = 3035, remove = FALSE)
# cv_summary() identifies presences through the response column stored in the
# cv_spatial object, so the point layer must use the archived column name.
names(points)[names(points) == "presence"] <- cv_object$column
archived_diagnostics <- readRDS(archive_file("cv_diagnostics"))
novelty <- if (exists("cv_summary", where = asNamespace("blockCV"), inherits = FALSE)) {
  diagnostics <- blockCV::cv_summary(cv = cv_object, x = points, r = predictor_layers,
                                     method = "MESS", num_sample = 2000L, seed = PARAMS$seed,
                                     progress = FALSE)
  verify("MESS novelty (% of test presences) equals archived diagnostics",
         archived_diagnostics$novelty$pct_novel, as.data.frame(diagnostics$novelty)$pct_novel, tolerance = 1e-9)
  verify("test presences per fold in the novelty table", archived_diagnostics$novelty$n_test,
         as.data.frame(diagnostics$novelty)$n_test)
  diagnostics$novelty
} else {
  verify("blockCV::cv_summary available in the installed blockCV", TRUE, FALSE, required = FALSE,
         note = "archived novelty table reported instead")
  archived_diagnostics$novelty
}
fwrite(as.data.table(novelty), output_file("tables", "cv_novelty_mess.csv"))
table_c4 <- merge(distance_summary, as.data.table(novelty), by = "fold", all.x = TRUE)
fwrite(table_c4, output_file("tables", "table_C4_cv_distances_novelty.csv"))

set.seed(PARAMS$seed)
autocorrelation <- blockCV::cv_spatial_autocor(r = predictor_layers, num_sample = 2000L,
                                               plot = FALSE, progress = FALSE)
ranges <- as.data.table(autocorrelation$range_table)
fwrite(ranges, output_file("tables", "cv_autocorrelation_ranges.csv"))
range_km <- ranges[[grep("range", names(ranges), ignore.case = TRUE)[1]]] / 1000
verify("autocorrelation range: minimum, median and maximum (km)", c(29.08, 69.99, 122.39),
       round(c(min(range_km), median(range_km), max(range_km)), 2), tolerance = 0.005,
       required = FALSE, note = "variograms use a random sample of 2000 cells")

finish_stage()
