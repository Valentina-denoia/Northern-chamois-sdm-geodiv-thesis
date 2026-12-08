# Stage 00 - Study grid and environmental predictors on the 1-km Alpine grid
#
# Rebuilds the 1-km EPSG:3035 grid from the Alpine Convention perimeter and the six
# baseline predictors (Table 2) from the archived source rasters, then compares
# every layer with the archived layer used in the thesis.
#   Grid:        rasterize(perimeter, 1-km template, touches = FALSE)
#   BIO12:       CHELSA v2.1 monthly precipitation 2000-2020 -> 12 monthly means -> sum
#                -> project(method = "mean") to the grid
#   Elevation:   Copernicus GLO-90 (native) -> project(method = "mean")
#   Slope:       terrain(slope, degrees, 8 neighbours) at native resolution -> mean
#   Tree cover:  MOD44B annual layers (values 0-100 kept) -> mean of valid years
#   Grassland and bare/sparse: ESA CCI / C3S annual fractions -> mean of valid years
# Outputs: outputs/data/environment/*.tif and outputs/verification/00_environment_checks.csv

source(file.path("R", "functions", "setup.R"))
start_stage("00_environment", "Study grid and environmental predictors")
terraOptions(progress = 0, memfrac = 0.5)
environment_dir <- output_file("data", "environment")
dir.create(environment_dir, recursive = TRUE, showWarnings = FALSE)

max_abs_difference <- function(a, b) {
  global(abs(a - b), "max", na.rm = TRUE)[1, 1]
}
na_pattern_mismatch <- function(a, b) {
  global(xor(is.na(a), is.na(b)), "sum", na.rm = TRUE)[1, 1]
}

# ---- 1. Study grid ---------------------------------------------------------
perimeter <- makeValid(aggregate(vect(archive_file("alpine_perimeter"))))
resolution <- PARAMS$grid_resolution_m
grid_template <- rast(
  ext = ext(floor(xmin(perimeter) / resolution) * resolution,
            ceiling(xmax(perimeter) / resolution) * resolution,
            floor(ymin(perimeter) / resolution) * resolution,
            ceiling(ymax(perimeter) / resolution) * resolution),
  resolution = resolution, crs = crs(perimeter))
grid_mask <- rasterize(perimeter, grid_template, field = 1, touches = FALSE)
names(grid_mask) <- "Alpine_grid"
writeRaster(grid_mask, file.path(environment_dir, "alpine_grid_1km.tif"), overwrite = TRUE)

archived_grid <- rast(archive_file("grid_mask_1km"))
verify("grid extent, resolution and dimensions equal archived grid", TRUE,
       isTRUE(compareGeom(grid_mask, archived_grid, crs = FALSE, stopOnError = FALSE)))
expected_crs <- sf::st_crs(3035)

generated_crs <- sf::st_crs(terra::crs(grid_mask))
archived_crs <- sf::st_crs(terra::crs(archived_grid))

verify("Generated and archived grids use EPSG:3035", TRUE,
       isTRUE(generated_crs == expected_crs) &&
       isTRUE(archived_crs == expected_crs))
verify("cells inside the perimeter", PARAMS$n_alpine_grid_cells,
       global(!is.na(grid_mask), "sum")[1, 1])
verify("cells differing from archived grid", 0, na_pattern_mismatch(grid_mask, archived_grid))
grid_mask <- archived_grid

# ---- 2. Climate: BIO12 -----------------------------------------------------
archived_bioclim_native <- rast(archive_file("chelsa_bioclim_native"))
if (RUN_OPTIONS$rebuild_climate) {
  monthly_dir <- archive_file("chelsa_monthly_dir")
  monthly_means <- lapply(1:12, function(month) {
    files <- file.path(monthly_dir, sprintf("CHELSA_pr_%02d_%d_Alpi_bbox_4_17.tif",
                                            month, PARAMS$first_year:PARAMS$last_year))
    if (!all(file.exists(files))) stop("Missing CHELSA precipitation files for month ", month)
    app(rast(files), fun = mean, na.rm = FALSE)
  })
  bio12_native <- app(rast(monthly_means), fun = sum, na.rm = FALSE)
  names(bio12_native) <- "BIO12_mm"
  verify("BIO12 native climatology equals archived layer", 0,
         max_abs_difference(bio12_native, archived_bioclim_native[["BIO12_mm"]]),
         tolerance = 1e-3, source = "chelsa_bioclim_native")
} else {
  bio12_native <- archived_bioclim_native[["BIO12_mm"]]
}
bio12_1km <- mask(project(bio12_native, grid_mask, method = "mean"), grid_mask)
names(bio12_1km) <- "BIO12_mm"
archived_bioclim_1km <- rast(archive_file("chelsa_bioclim_1km"))
verify("BIO12 on the 1-km grid equals archived layer", 0,
       max_abs_difference(bio12_1km, archived_bioclim_1km[["BIO12_mm"]]),
       tolerance = 1e-3, source = "chelsa_bioclim_1km")

# ---- 3. Topography ---------------------------------------------------------
dem_native <- rast(archive_file("dem_native_bbox"))
slope_native <- rast(archive_file("slope_native_bbox"))
if (RUN_OPTIONS$rebuild_native_slope) {
  slope_rebuilt <- terrain(dem_native, v = "slope", unit = "degrees", neighbors = 8)
  verify("native slope equals archived native slope", 0,
         max_abs_difference(slope_rebuilt, slope_native), tolerance = 1e-4,
         source = "slope_native_bbox")
}
topography_1km <- mask(c(project(dem_native, grid_mask, method = "mean"),
                         project(slope_native, grid_mask, method = "mean")), grid_mask)
names(topography_1km) <- c("Elevation_m", "Slope_deg")
archived_topography <- rast(archive_file("topography_1km"))
verify("elevation on the 1-km grid equals archived layer", 0,
       max_abs_difference(topography_1km[[1]], archived_topography[[1]]), tolerance = 1e-3)
verify("slope on the 1-km grid equals archived layer", 0,
       max_abs_difference(topography_1km[[2]], archived_topography[[2]]), tolerance = 1e-4)

# ---- 4. Tree cover (MOD44B) ------------------------------------------------
modis_dir <- archive_file("modis_annual_dir")
modis_files <- file.path(modis_dir, sprintf("MOD44B_TreeCover_%d_Alpi_1km.tif",
                                            PARAMS$first_year:PARAMS$last_year))
verify("annual MOD44B layers available", 21L, sum(file.exists(modis_files)))
if (RUN_OPTIONS$rebuild_modis_from_hdf) {
  hdf_files <- list.files(archive_file("modis_hdf_dir"), pattern = "\\.hdf$", full.names = TRUE)
  verify("MOD44B HDF files available", 42L, length(hdf_files))
  perimeter_sinusoidal <- NULL
  for (year in PARAMS$first_year:PARAMS$last_year) {
    year_files <- hdf_files[grepl(paste0("^MOD44B\\.A", year, "[0-9]{3}\\."), basename(hdf_files))]
    tiles <- lapply(c("h18v04", "h19v04"), function(tile) {
      sds(year_files[grepl(paste0("\\.", tile, "\\."), year_files)])[1]
    })
    if (is.null(perimeter_sinusoidal)) perimeter_sinusoidal <- project(perimeter, crs(tiles[[1]]))
    mosaic <- merge(crop(tiles[[1]], perimeter_sinusoidal), crop(tiles[[2]], perimeter_sinusoidal),
                    algo = 3)
    mosaic <- ifel(mosaic >= 0 & mosaic <= 100, mosaic, NA)
    tree_year <- project(mosaic, grid_mask, method = "mean")
    verify(sprintf("MOD44B %d rebuilt from HDF equals archived annual layer", year), 0,
           max_abs_difference(tree_year, rast(modis_files[year - PARAMS$first_year + 1L])),
           tolerance = 1e-4, required = FALSE)
  }
}
tree_cover <- app(rast(modis_files), mean, na.rm = TRUE)
names(tree_cover) <- "TreeCover_pct"
archived_tree <- rast(archive_file("treecover_mean_1km"))[[1]]
verify("mean tree cover 2000-2020 equals archived layer", 0,
       max_abs_difference(tree_cover, archived_tree), tolerance = 1e-4)

# ---- 5. Land-cover fractions (ESA CCI / C3S) -------------------------------
esa_dir <- archive_file("esa_annual_dir")
landcover <- list()
for (habitat in c("Grassland", "BareSparse")) {
  annual_files <- file.path(esa_dir, sprintf("ESA_%s_pct_%d_Alpi_1km.tif", habitat,
                                             PARAMS$first_year:PARAMS$last_year))
  verify(sprintf("annual %s layers available", habitat), 21L, sum(file.exists(annual_files)))
  habitat_mean <- app(rast(annual_files), mean, na.rm = TRUE)
  names(habitat_mean) <- paste0(habitat, "_pct")
  archived_mean <- rast(archive_file(paste0("esa_", tolower(habitat), "_mean")))[[1]]
  verify(sprintf("mean %s fraction equals archived layer", habitat), 0,
         max_abs_difference(habitat_mean, archived_mean), tolerance = 1e-4)
  landcover[[habitat]] <- habitat_mean
}
if (RUN_OPTIONS$rebuild_esa_from_netcdf) {
  # Only the 2010-2020 NetCDF files are present in the archive.
  netcdf_files <- list.files(archive_file("esa_netcdf_dir"), pattern = "\\.nc$", full.names = TRUE)
  classes <- list(Grassland = 130, BareSparse = c(150, 153, 200, 201, 202))
  for (path in netcdf_files) {
    year <- as.integer(sub("^.*-([0-9]{4})-.*$", "\\1", basename(path)))
    land_cover <- sds(path)[1]
    for (habitat in names(classes)) {
      fraction <- mask(project(ifel(land_cover %in% classes[[habitat]], 1, 0), grid_mask,
                               method = "average"), grid_mask) * 100
      archived_year <- rast(file.path(esa_dir, sprintf("ESA_%s_pct_%d_Alpi_1km.tif", habitat, year)))
      verify(sprintf("ESA %s %d rebuilt from NetCDF equals archived annual layer", habitat, year),
             0, max_abs_difference(fraction, archived_year), tolerance = 1e-4, required = FALSE)
    }
  }
}

# ---- 6. Baseline stack and modelling domain --------------------------------
baseline_stack <- c(topography_1km, bio12_1km, tree_cover, landcover$Grassland,
                    landcover$BareSparse)
baseline_stack <- baseline_stack[[BASELINE_PREDICTORS]]
baseline_stack <- mask(baseline_stack, grid_mask)
writeRaster(baseline_stack, file.path(environment_dir, "baseline_predictors_1km.tif"),
            overwrite = TRUE)
complete_cells <- app(!is.na(baseline_stack), sum) == length(BASELINE_PREDICTORS)
model_domain <- ifel(!is.na(grid_mask) & complete_cells, 1, NA)
names(model_domain) <- "Model_domain"
writeRaster(model_domain, file.path(environment_dir, "model_domain_1km.tif"), overwrite = TRUE)

archived_stack <- rast(archive_file("baseline_stack"))
for (predictor in BASELINE_PREDICTORS) {
  verify(sprintf("%s in rebuilt baseline stack equals archived stack", predictor), 0,
         max_abs_difference(baseline_stack[[predictor]], archived_stack[[predictor]]),
         tolerance = 1e-3)
}
verify("cells with all six predictors", PARAMS$n_complete_cells,
       global(model_domain, "sum", na.rm = TRUE)[1, 1])
verify("modelling domain equals archived mask", 0,
       na_pattern_mismatch(model_domain, rast(archive_file("model_mask"))))
verify("cells lacking only tree cover", PARAMS$n_alpine_grid_cells - PARAMS$n_complete_cells,
       global(!is.na(grid_mask) & is.na(baseline_stack[["TreeCover_pct"]]), "sum")[1, 1],
       required = FALSE, note = "Thesis: 455 grid cells lack MODIS tree cover")

finish_stage()
