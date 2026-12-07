# Stage 02 - Multiscale detrended roughness Sq at 1, 3, 5 and 9 km (Section 2.4, Table 3)
#
# Sq is the sample standard deviation of 100-m elevation residuals after removal
# of a least-squares plane fitted to each square window. Four within-block
# moments per 1-km cell (sum z, sum z^2, sum z*row, sum z*column) are computed
# from the 100-m DEM extended by a corrected 4-km buffer; window sums of these
# moments give Sq for 3 x 3, 5 x 5 and 9 x 9 blocks (sq_from_moments()). The
# 1-km layer uses the same formula with one block. Direct least-squares fits on
# sampled windows provide an independent check.
# Outputs: outputs/data/roughness/Sq_detrended_<k>km.tif, roughness_direct_checks.csv
#          and the verification log.

source(file.path("R", "functions", "setup.R"))
source(file.path("R", "functions", "roughness.R"))
start_stage("02_roughness", "Multiscale detrended roughness")
terraOptions(progress = 0, memfrac = 0.5)
roughness_dir <- output_file("data", "roughness")
dir.create(roughness_dir, recursive = TRUE, showWarnings = FALSE)

reference_grid <- rast(archive_file("baseline_stack"))[[1]]
dem_extended <- rast(archive_file("dem_100m_extended"))
archived_moments <- rast(archive_file("elevation_moments_1km"))
verify("extended DEM resolution is 100 m", c(100, 100), res(dem_extended))
verify("moment raster has four layers", 4L, nlyr(archived_moments))
verify("DEM and moment grids are aligned (10 x 10 cells per block)", TRUE,
       nrow(dem_extended) == 10L * nrow(archived_moments) &&
         ncol(dem_extended) == 10L * ncol(archived_moments) &&
         isTRUE(all.equal(as.vector(ext(dem_extended)), as.vector(ext(archived_moments)))))

# The archived Sq layers (used by every model) are derived from the archived
# moments; they are recomputed here from those moments.
moments <- archived_moments
dem_note <- paste("The archived 100-m DEM file was rewritten on 22 November 2026, after the",
                  "moments and Sq layers (15 November 2026) were produced")

archived_layers <- list(
  "1" = rast(archive_file("sq_1km"))[[2]], "3" = rast(archive_file("sq_3km")),
  "5" = rast(archive_file("sq_5km")), "9" = rast(archive_file("sq_9km")))

for (scale_km in PARAMS$roughness_windows_km) {
  sq_layer <- crop(sq_from_moments(moments, scale_km), reference_grid)
  archived <- archived_layers[[as.character(scale_km)]]
  if (!isTRUE(compareGeom(sq_layer, archived, crs = FALSE, stopOnError = FALSE))) {
    archived <- crop(extend(archived, reference_grid), reference_grid)
  }
  stopifnot(isTRUE(compareGeom(sq_layer, archived, crs = FALSE, stopOnError = FALSE)))
  sq_layer <- mask(sq_layer, archived)
  writeRaster(sq_layer, file.path(roughness_dir, sprintf("Sq_detrended_%dkm.tif", scale_km)),
              overwrite = TRUE)
  verify(sprintf("Sq %d km from moments equals archived raster", scale_km), 0,
         global(abs(sq_layer - archived), "max", na.rm = TRUE)[1, 1], tolerance = 1e-3,
         note = "archived rasters are stored in single precision")
  verify(sprintf("Sq %d km cells with values", scale_km),
         global(!is.na(archived), "sum")[1, 1], global(!is.na(sq_layer), "sum")[1, 1])
}

# Independent checks on randomly chosen windows centred on modelling cells:
# (a) direct least-squares plane fits versus the moment algebra applied to the
#     same elevations (tests the algorithm);
# (b) direct fits on the current DEM file versus the archived Sq rasters
#     (tests whether the current DEM file is the one used for the archive).
model_cells <- read_archive_rds("model_dataset")$cell_id
set.seed(PARAMS$seed)
direct_checks <- rbindlist(lapply(PARAMS$roughness_windows_km, function(scale_km) {
  cells <- sample(model_cells, RUN_OPTIONS$n_direct_windows_per_scale)
  xy <- xyFromCell(reference_grid, cells)
  archived_values <- terra::extract(archived_layers[[as.character(scale_km)]], xy)[[1]]
  rbindlist(lapply(seq_along(cells), function(i) {
    window <- dem_window(dem_extended, xy[i, 1], xy[i, 2], scale_km)
    usable <- !is.null(window) && all(is.finite(window))
    data.table(scale_km = scale_km, cell_id = cells[i],
               sq_direct = if (usable) sq_detrended(window) else NA_real_,
               sq_moment_algebra = if (usable) sq_from_window_moments(window) else NA_real_,
               sq_archived = archived_values[i])
  }))
}))
direct_checks[, `:=`(algebra_difference = abs(sq_direct - sq_moment_algebra),
                     archive_difference = abs(sq_direct - sq_archived))]
fwrite(direct_checks, output_file("verification", "roughness_direct_windows.csv"))
verify("direct windows evaluated", 4L * RUN_OPTIONS$n_direct_windows_per_scale,
       sum(is.finite(direct_checks$sq_direct)))
verify("direct plane fit equals moment algebra on identical elevations (m)", 0,
       max(direct_checks$algebra_difference), tolerance = 1e-6)
verify("direct fits on the current DEM file versus archived Sq (maximum, m)", 0,
       max(direct_checks$archive_difference), tolerance = 1e-3, required = FALSE,
       note = paste0(dem_note, "; thesis reports 1.473e-5 m for the historical DEM; ",
                     sprintf("median difference %.4f m", median(direct_checks$archive_difference))))

# Optional: moments recomputed from the current DEM file for the whole grid,
# quantifying the effect of the DEM rewrite on Sq at the modelling cells.
if (RUN_OPTIONS$rebuild_moments_from_dem) {
  current_moments <- fast_block_moments(dem_extended,
                                        file.path(roughness_dir, "elevation_moments_current_dem.tif"))
  model_xy <- xyFromCell(reference_grid, model_cells)
  differences <- rbindlist(lapply(PARAMS$roughness_windows_km, function(scale_km) {
    current_sq <- crop(sq_from_moments(current_moments, scale_km), reference_grid)
    archived_values <- terra::extract(archived_layers[[as.character(scale_km)]], model_xy)[[1]]
    current_values <- terra::extract(current_sq, model_xy)[[1]]
    data.table(scale_km = scale_km, max_abs_difference_m = max(abs(current_values - archived_values)),
               mean_abs_difference_m = mean(abs(current_values - archived_values)),
               max_relative_difference_pct = 100 * max((abs(current_values - archived_values) /
                                                          archived_values)[archived_values >= 1]),
               spearman_rho = cor(current_values, archived_values, method = "spearman"))
  }))
  fwrite(differences, output_file("verification", "roughness_current_dem_differences.csv"))
  verify("Sq from the current DEM file versus archived Sq at the 12,705 cells (maximum, m)", 0,
         max(differences$max_abs_difference_m), tolerance = 1e-3, required = FALSE, note = dem_note)
}

finish_stage()
