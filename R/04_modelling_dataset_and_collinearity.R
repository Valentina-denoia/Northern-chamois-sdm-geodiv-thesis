# Stage 04 - Modelling dataset and predictor collinearity (Sections 2.3 and 2.5; Section 3.1)
#
# Extracts the six baseline predictors and the four Sq layers at the 12,705
# sampled cells, compares the result with the archived modelling dataset, and
# computes Spearman correlations and variance inflation factors
# (VIF = 1 / (1 - R^2), each predictor regressed on the others) on the
# modelling observations and on 10,000 grid cells sampled with set.seed(42).
# Outputs: outputs/data/model_dataset.rds, outputs/tables/collinearity_*.csv and
#          the verification log.

source(file.path("R", "functions", "setup.R"))
start_stage("04_dataset", "Modelling dataset and collinearity")

baseline_raster <- rast(archive_file("baseline_stack"))
roughness_dir <- output_file("data", "roughness")
sq_layer <- function(scale_km) {
  own <- file.path(roughness_dir, sprintf("Sq_detrended_%dkm.tif", scale_km))
  if (file.exists(own)) return(rast(own))
  if (scale_km == 1L) rast(archive_file("sq_1km"))[[2]] else rast(archive_file(sprintf("sq_%dkm", scale_km)))
}
predictor_stack <- c(baseline_raster[[BASELINE_PREDICTORS]],
                     rast(lapply(PARAMS$roughness_windows_km, sq_layer)))
names(predictor_stack) <- c(BASELINE_PREDICTORS, paste0("Sq_detrended_", PARAMS$roughness_windows_km, "km"))
all_predictors <- names(predictor_stack)

design_file <- output_file("data", "sampling", "sampling_design.csv")
design <- if (file.exists(design_file)) fread(design_file) else read_archive_table("sampling_folds")
values_at_cells <- as.data.table(predictor_stack[design$cell_id])
model_data <- cbind(design[, .(cell_id, x_3035, y_3035, presence, fold)], values_at_cells)
presence_cells <- fread(output_file("data", "occurrences", "presence_cells_2705.csv"))
model_data <- merge(model_data, presence_cells[, .(cell_id, countryCode, stable_assignment)],
                    by = "cell_id", all.x = TRUE, sort = FALSE)

model_data <- model_data[match(design$cell_id, cell_id)]
verify("all predictor values finite", TRUE, all(is.finite(as.matrix(model_data[, ..all_predictors]))))

archived <- read_archive_rds("model_dataset")
verify("cell order equals archived dataset", TRUE, identical(as.integer(model_data$cell_id),
                                                             as.integer(archived$cell_id)))
verify("presence and fold columns equal archived dataset", TRUE,
       identical(as.integer(model_data$presence), as.integer(archived$presence)) &&
         identical(as.integer(model_data$fold), as.integer(archived$fold)))
for (predictor in all_predictors) {
  verify(sprintf("%s equals archived dataset", predictor), 0,
         max(abs(model_data[[predictor]] - archived[[predictor]])), tolerance = 1e-3)
}
# Retain the original modelling inputs and metadata after verification.
model_data[, (all_predictors) := archived[, all_predictors, with = FALSE]]

model_data[, countryCode := archived$countryCode]
model_data[, stable_assignment := archived$stable_assignment]
saveRDS(model_data, output_file("data", "model_dataset.rds"))

# ---- Collinearity ----------------------------------------------------------
vif_values <- function(data, predictors) {
  data <- as.data.frame(data)[, predictors]
  vapply(predictors, function(p) {
    r_squared <- summary(lm(reformulate(setdiff(predictors, p), response = p), data = data))$r.squared
    1 / (1 - r_squared)
  }, numeric(1))
}
spearman <- function(data, predictors) cor(as.data.frame(data)[, predictors], method = "spearman")

scenario_c <- SCENARIOS$C_3km
rho <- spearman(model_data, scenario_c)
fwrite(as.data.table(rho, keep.rownames = "predictor"), output_file("tables", "collinearity_spearman_C_model_data.csv"))
verify("rho Sq 3 km - slope", 0.735, rho["Sq_detrended_3km", "Slope_deg"], tolerance = 5e-4)
verify("rho elevation - slope", 0.597, rho["Elevation_m", "Slope_deg"], tolerance = 5e-4)
verify("rho elevation - Sq 3 km", 0.585, rho["Elevation_m", "Sq_detrended_3km"], tolerance = 5e-4)
verify("rho tree cover - bare/sparse", -0.618, rho["TreeCover_pct", "BareSparse_pct"], tolerance = 5e-4)

grid_values <- as.data.table(values(predictor_stack, mat = TRUE))
grid_values[, `:=`(Sq_original_1km = values(rast(archive_file("sq_1km"))[[1]], mat = FALSE))]
valid_ids <- which(rowSums(is.finite(as.matrix(grid_values[, c(BASELINE_PREDICTORS, "Sq_detrended_3km"), with = FALSE]))) == 7L)
set.seed(PARAMS$seed)
grid_sample <- grid_values[sample(valid_ids, 10000L)]

vif_table <- rbindlist(list(
  data.table(sample = "12,705 modelling observations", configuration = "A_Baseline",
             t(vif_values(model_data, BASELINE_PREDICTORS))),
  data.table(sample = "12,705 modelling observations", configuration = "C_3km",
             t(vif_values(model_data, scenario_c))),
  data.table(sample = "10,000 grid cells", configuration = "A_Baseline",
             t(vif_values(grid_sample, BASELINE_PREDICTORS))),
  data.table(sample = "10,000 grid cells", configuration = "C_3km",
             t(vif_values(grid_sample, scenario_c))),
  data.table(sample = "10,000 grid cells", configuration = "Baseline + Sq 1 km not detrended",
             t(vif_values(grid_sample[is.finite(Sq_original_1km)], c(BASELINE_PREDICTORS, "Sq_original_1km")))),
  data.table(sample = "10,000 grid cells", configuration = "Baseline + Sq 1 km detrended",
             t(vif_values(grid_sample, c(BASELINE_PREDICTORS, "Sq_detrended_1km"))))
), fill = TRUE)
vif_columns <- setdiff(names(vif_table), c("sample", "configuration"))
vif_table[, max_vif := do.call(pmax, c(.SD, na.rm = TRUE)), .SDcols = vif_columns]
fwrite(vif_table, output_file("tables", "collinearity_vif.csv"))
archived_vif <- read_archive_table("vif_maxima")
verify("maximum VIF, 12,705 observations, baseline", 3.185, vif_table[1, max_vif], tolerance = 5e-4)
verify("maximum VIF, 12,705 observations, scenario C", 3.201, vif_table[2, max_vif], tolerance = 5e-4)
verify("maximum VIF, 10,000 grid cells, baseline", 3.302, vif_table[3, max_vif], tolerance = 5e-4,
       required = FALSE, note = "depends on the 10,000-cell sample")
verify("maximum VIF, 10,000 grid cells, scenario C", 3.316, vif_table[4, max_vif], tolerance = 5e-4,
       required = FALSE)
verify("exploratory 1-km: maximum VIF with undetrended Sq", 9.356, vif_table[5, max_vif],
       tolerance = 5e-4, required = FALSE)
verify("exploratory 1-km: VIF of undetrended Sq", 7.647, vif_table[5, Sq_original_1km],
       tolerance = 5e-4, required = FALSE)
verify("exploratory 1-km: maximum VIF with detrended Sq", 3.351, vif_table[6, max_vif],
       tolerance = 5e-4, required = FALSE)
verify("exploratory 1-km: VIF of detrended Sq", 2.396, vif_table[6, Sq_detrended_1km],
       tolerance = 5e-4, required = FALSE)

# Fold-wise VIF within the training partitions (Section 2.5).
fold_vif <- rbindlist(lapply(FOLDS, function(k) {
  data.table(training_excludes_fold = k, configuration = c("A_Baseline", "C_3km"),
             max_vif = c(max(vif_values(model_data[fold != k], BASELINE_PREDICTORS)),
                         max(vif_values(model_data[fold != k], scenario_c))))
}))
fwrite(fold_vif, output_file("tables", "collinearity_vif_training_folds.csv"))

# Temperature diagnostics (Section 2.3): BIO5 and BIO6 at the modelling cells.
bioclim <- rast(archive_file("chelsa_bioclim_1km"))
temperature <- as.data.table(bioclim[[c("BIO5_C", "BIO6_C")]][model_data$cell_id])
temperature_data <- cbind(model_data[, ..BASELINE_PREDICTORS], temperature)
verify("rho elevation - BIO5", -0.958, cor(temperature_data$Elevation_m, temperature_data$BIO5_C,
                                          method = "spearman"), tolerance = 5e-4)
verify("rho elevation - BIO6", -0.938, cor(temperature_data$Elevation_m, temperature_data$BIO6_C,
                                          method = "spearman"), tolerance = 5e-4)
temperature_vif <- vif_values(temperature_data, c(BASELINE_PREDICTORS, "BIO5_C", "BIO6_C"))
verify("VIF of elevation, BIO5 and BIO6 with both temperatures added", c(18.1, 24.5, 13.6),
       round(temperature_vif[c("Elevation_m", "BIO5_C", "BIO6_C")], 1), tolerance = 0.05)
fwrite(data.table(predictor = names(temperature_vif), vif = temperature_vif),
       output_file("tables", "collinearity_temperature_vif.csv"))

# Distribution of Sq at 3 km (Section 3.1; Figure 9 range).
verify("Sq 3 km 5th and 95th percentiles (m)", c(24.62, 231.75),
       round(quantile(model_data$Sq_detrended_3km, c(0.05, 0.95), names = FALSE), 2), tolerance = 0.005)

finish_stage()
