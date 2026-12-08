# Stage 10 - Topographic control descriptors at 3 km (Section 2.7; Table 7; Tables C.5-C.6)
#
# RAW_3km: root-mean-square deviation of 100-m elevations from the window mean
#          (no plane removal) over 3 x 3 blocks, from the archived block moments:
#          sqrt((S_zz - S_z^2 / 900) / 899).
# SLOPE_3km: mean 100-m slope (terrain(), degrees, 8 neighbours) over 3 x 3 blocks.
# Each replaces Sq_detrended_3km in scenario C; GLM, GAM and RF are refitted on
# the original folds (2 descriptors x 3 algorithms x 5 folds = 30 models) and
# compared with scenario C through paired fold differences.
# Outputs: outputs/data/topographic_controls/*.tif, outputs/tables/table_7_*.csv,
#          table_C5_*.csv, table_C6_*.csv and the verification log.

source(file.path("R", "functions", "setup.R"))
source(file.path("R", "functions", "models.R"))
require_packages(c("sdm", "ranger", "mgcv"))
start_stage("10_topographic_controls", "Sensitivity: topographic control descriptors")
terraOptions(progress = 0, memfrac = 0.5)
control_dir <- output_file("data", "topographic_controls")
dir.create(control_dir, recursive = TRUE, showWarnings = FALSE)

reference_grid <- rast(archive_file("baseline_stack"))[[1]]
sq_3km <- rast(archive_file("sq_3km"))
moments <- rast(archive_file("elevation_moments_1km"))
window <- matrix(1, 3, 3)
n_cells <- 900
sum_z <- focal(moments[[1]], w = window, fun = "sum", na.rm = FALSE, fillvalue = NA)
sum_z2 <- focal(moments[[2]], w = window, fun = "sum", na.rm = FALSE, fillvalue = NA)
variance_raw <- (sum_z2 - sum_z^2 / n_cells) / (n_cells - 1)
variance_raw <- ifel(variance_raw < 0 & variance_raw > -1e-6, 0, variance_raw)
raw_3km <- crop(sqrt(variance_raw), reference_grid)
raw_3km <- ifel(!is.na(reference_grid) & !is.na(sq_3km), raw_3km, NA)
names(raw_3km) <- "Sq_undetrended_3km"
writeRaster(raw_3km, file.path(control_dir, "Sq_undetrended_3km.tif"), overwrite = TRUE)
archived_raw <- rast(archive_file("sq_undetrended_3km"))
verify("RAW 3 km equals archived raster", 0, global(abs(raw_3km - archived_raw), "max", na.rm = TRUE)[1, 1],
       tolerance = 1e-6)

# Slope: the archived 100-m slope raster (computed on 21 November 2026 from the
# DEM state used for the moments) is aggregated as in the original analysis.
control_archive <- dirname(archive_file("sq_undetrended_3km"))
slope_100m_archived <- rast(file.path(control_archive, "19a_Slope_100m.tif"))
slope_1km_blocks <- rast(file.path(control_archive, "19a_Slope_mean_1km_blocks.tif"))
slope_1km <- aggregate(slope_100m_archived, fact = PARAMS$cells_per_km, fun = "mean", na.rm = FALSE)
verify("1-km block means of the 100-m slope equal the archived block layer (degrees)", 0,
       global(abs(slope_1km - slope_1km_blocks), "max", na.rm = TRUE)[1, 1], tolerance = 1e-5,
       note = "differences of order 1e-6 degrees reflect single-precision storage")
# The archived 3-km layer was computed from the archived 1-km block layer.
slope_3km <- focal(slope_1km_blocks, w = window, fun = "mean", na.rm = FALSE, fillvalue = NA)
slope_3km <- crop(slope_3km, reference_grid)
slope_3km <- ifel(!is.na(reference_grid) & !is.na(sq_3km), slope_3km, NA)
names(slope_3km) <- "Slope_mean_3km"
writeRaster(slope_3km, file.path(control_dir, "Slope_mean_3km.tif"), overwrite = TRUE)
archived_slope <- rast(archive_file("slope_mean_3km"))
verify("SLOPE 3 km equals archived raster", 0,
       global(abs(slope_3km - archived_slope), "max", na.rm = TRUE)[1, 1], tolerance = 1e-6)

dem_extended <- rast(archive_file("dem_100m_extended"))
slope_100m_current <- terrain(dem_extended, v = "slope", unit = "degrees", neighbors = 8)
verify("100-m slope from the current DEM file versus archived 100-m slope (maximum, degrees)", 0,
       global(abs(slope_100m_current - slope_100m_archived), "max", na.rm = TRUE)[1, 1],
       tolerance = 1e-4, required = FALSE,
       note = "the archived 100-m DEM file was rewritten on 22 November 2026")

model_data <- readRDS(output_file("data", "model_dataset.rds"))
model_data[, `:=`(Sq_undetrended_3km = raw_3km[cell_id][[1]], Slope_mean_3km = slope_3km[cell_id][[1]])]
archived_controls <- read_archive_rds("model_dataset_controls")
verify("RAW values at the 12,705 cells equal archived dataset", 0,
       max(abs(model_data$Sq_undetrended_3km - archived_controls$Sq_undetrended_3km)), tolerance = 1e-6)
verify("SLOPE values at the 12,705 cells equal archived dataset", 0,
       max(abs(model_data$Slope_mean_3km - archived_controls$Slope_mean_3km)), tolerance = 1e-6)
verify("RAW is never smaller than detrended Sq", 0L,
       sum(model_data$Sq_undetrended_3km < model_data$Sq_detrended_3km - 0.01))

descriptors <- model_data[, .(
  descriptor = c("Sq_detrended_3km", "Sq_undetrended_3km", "Slope_mean_3km"),
  mean = c(mean(Sq_detrended_3km), mean(Sq_undetrended_3km), mean(Slope_mean_3km)),
  median = c(median(Sq_detrended_3km), median(Sq_undetrended_3km), median(Slope_mean_3km)))]
fwrite(descriptors, output_file("tables", "topographic_descriptors_summary.csv"))
verify("means of Sq, RAW and SLOPE", c(126.15, 202.81, 20.39), round(descriptors$mean, 2), tolerance = 0.005)
verify("medians of Sq, RAW and SLOPE", c(125.19, 203.67, 21.91), round(descriptors$median, 2), tolerance = 0.005)
rho <- c(raw_vs_detrended = cor(model_data$Sq_undetrended_3km, model_data$Sq_detrended_3km, method = "spearman"),
         raw_vs_slope = cor(model_data$Sq_undetrended_3km, model_data$Slope_deg, method = "spearman"),
         slope3_vs_slope = cor(model_data$Slope_mean_3km, model_data$Slope_deg, method = "spearman"))
verify("Spearman rho RAW-Sq, RAW-slope, SLOPE3-slope", c(0.712, 0.803, 0.887), round(rho, 3), tolerance = 5e-4)

# Direct 30 x 30 window checks at 20 cells (set.seed(42)).
set.seed(PARAMS$seed)
check_cells <- sample(model_data$cell_id, 20L)
xy <- xyFromCell(reference_grid, check_cells)
direct <- rbindlist(lapply(seq_len(nrow(xy)), function(i) {
  extent_i <- ext(xy[i, 1] - 1500, xy[i, 1] + 1500, xy[i, 2] - 1500, xy[i, 2] + 1500)
  z <- values(crop(dem_extended, extent_i), mat = FALSE)
  s <- values(crop(slope_100m_archived, extent_i), mat = FALSE)
  data.table(cell_id = check_cells[i], raw_direct_current_dem = sd(z),
             raw_raster = model_data[cell_id == check_cells[i], Sq_undetrended_3km],
             slope_direct = mean(s), slope_raster = model_data[cell_id == check_cells[i], Slope_mean_3km])
}))
fwrite(direct, output_file("verification", "topographic_direct_windows.csv"))
verify("direct mean slope equals SLOPE raster (maximum, degrees)", 0,
       max(abs(direct$slope_direct - direct$slope_raster)), tolerance = 1e-5)
verify("direct RAW on the current DEM file equals RAW raster (maximum, m)", 0,
       max(abs(direct$raw_direct_current_dem - direct$raw_raster)), tolerance = 1e-6, required = FALSE,
       note = "thesis value 4.21e-11 m was obtained before the DEM file was rewritten")

# ---- Models ----------------------------------------------------------------------
results <- run_fold_experiment("topographic", model_data, TOPOGRAPHIC_CONTROL_SCENARIOS, ALGORITHMS,
                               output_file("models", "sensitivity_topographic"),
                               refit = RUN_OPTIONS$refit_sensitivity_models)
results[, auc := auc_refitted]
benchmark <- fread(output_file("tables", "benchmark_metrics_75.csv"))[scenario %in% c("A_Baseline", "C_3km")]
all_auc <- rbind(benchmark[, .(algorithm, scenario, fold, auc)], results[, .(algorithm, scenario, fold, auc)])
wide <- dcast(all_auc, algorithm + fold ~ scenario, value.var = "auc")
wide[, `:=`(delta_c_raw = C_3km - RAW_3km, delta_c_slope = C_3km - SLOPE_3km)]
fwrite(wide, output_file("tables", "table_C6_topographic_controls_by_fold.csv"))

archived <- read_archive_table("topographic_paired_auc")
check <- merge(wide, archived[, .(algorithm, fold, RAW_archived = RAW_3km, SLOPE_archived = SLOPE_3km)],
               by = c("algorithm", "fold"))
verify("models evaluated", 30L, nrow(results))
verify("RAW AUC equals archived AUC", 0, max(abs(check$RAW_3km - check$RAW_archived)), tolerance = 1e-10)
verify("SLOPE AUC equals archived AUC", 0, max(abs(check$SLOPE_3km - check$SLOPE_archived)), tolerance = 1e-10)

table_c5 <- wide[, .(mean_auc_A = mean(A_Baseline), mean_auc_C = mean(C_3km), mean_auc_RAW = mean(RAW_3km),
                     mean_auc_SLOPE = mean(SLOPE_3km)), by = algorithm]
table_7 <- wide[, .(mean_delta_c_raw = mean(delta_c_raw), sd_delta_c_raw = sd(delta_c_raw),
                    positive_c_raw = sum(delta_c_raw > 0), mean_delta_c_slope = mean(delta_c_slope),
                    sd_delta_c_slope = sd(delta_c_slope), positive_c_slope = sum(delta_c_slope > 0)),
                by = algorithm]
fwrite(table_c5, output_file("tables", "table_C5_topographic_controls_mean_auc.csv"))
fwrite(table_7, output_file("tables", "table_7_topographic_controls.csv"))

finish_stage()
