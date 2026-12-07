# Listing A.1 - Occurrence screening, background sampling and spatial folds
library(data.table)
library(terra)
library(sf)
library(blockCV)
# Condensed from R/01_occurrence_screening.R and R/03_background_and_spatial_folds.R
source(file.path("R", "functions", "setup.R"))  # parameters and archive_file()
baseline_raster <- rast(archive_file("baseline_stack"))
predictor_values <- cbind(values(baseline_raster, mat = TRUE), values(rast(archive_file("sq_3km")), mat = TRUE))
valid_ids <- which(rowSums(is.finite(predictor_values)) == ncol(predictor_values))

records <- fread(archive_file("gbif_raw"), sep = "\t")
taxon <- trimws(tolower(as.character(records$species)))
record_year <- as.numeric(records$year)
longitude <- as.numeric(records$decimalLongitude)
latitude <- as.numeric(records$decimalLatitude)
uncertainty <- as.numeric(records$coordinateUncertaintyInMeters)
eligible <- !is.na(taxon) & taxon == "rupicapra rupicapra" & is.finite(record_year) &
  record_year >= 2000 & record_year <= 2020 &
  is.finite(longitude) & is.finite(latitude) &
  abs(longitude) <= 180 & abs(latitude) <= 90 &
  !(longitude == 0 & latitude == 0) &
  is.finite(uncertainty) & uncertainty >= 0 & uncertainty <= 500
eligible[is.na(eligible)] <- FALSE
candidates <- copy(records[which(eligible)])
stopifnot(nrow(candidates) == 25006L)
points <- vect(data.frame(longitude = longitude[eligible], latitude = latitude[eligible]),
               geom = c("longitude", "latitude"), crs = "EPSG:4326")
xy <- crds(project(points, crs(baseline_raster)))
candidates[, cell_id := cellFromXY(baseline_raster, xy)]
elevation <- extract(baseline_raster[["Elevation_m"]], xy)[[1]]
inside <- !is.na(candidates$cell_id) & is.finite(elevation)
candidates <- candidates[inside]
xy <- xy[inside, , drop = FALSE]
stopifnot(nrow(candidates) == 24254L)

issues <- fifelse(is.na(candidates$issue), "", as.character(candidates$issue))
mismatch <- grepl("(^|;)COUNTRY_COORDINATE_MISMATCH(;|$)", issues)
candidates <- candidates[!mismatch]
xy <- xy[!mismatch, , drop = FALSE]
stopifnot(nrow(candidates) == 24251L)

x_offset <- (xy[, 1] - xmin(baseline_raster)) %% 1000
y_offset <- (xy[, 2] - ymin(baseline_raster)) %% 1000
edge_distance <- pmin(x_offset, 1000 - x_offset, y_offset, 1000 - y_offset)
candidates[, `:=`(stable_assignment = as.numeric(coordinateUncertaintyInMeters) <= edge_distance,
                  stability_margin_m = edge_distance - as.numeric(coordinateUncertaintyInMeters))]
setorderv(candidates, c("cell_id", "stable_assignment", "coordinateUncertaintyInMeters",
                       "stability_margin_m", "gbifID"), order = c(1L, -1L, 1L, -1L, 1L))
presence_cells <- candidates[, .SD[1], by = cell_id]
stopifnot(nrow(presence_cells) == 2705L, sum(presence_cells$stable_assignment) == 1880L)

set.seed(42L)
background_ids <- sample(setdiff(valid_ids, presence_cells$cell_id), 10000L)
sampled_ids <- c(presence_cells$cell_id, background_ids)
sampled_xy <- xyFromCell(baseline_raster, sampled_ids)
sampling_data <- data.table(cell_id = sampled_ids, x_3035 = sampled_xy[, 1],
                            y_3035 = sampled_xy[, 2], presence = rep(c(1L, 0L), c(2705L, 10000L)))

spatial_points <- st_as_sf(as.data.frame(sampling_data), coords = c("x_3035", "y_3035"),
                           crs = 3035, remove = FALSE)
spatial_cv <- cv_spatial(x = spatial_points, column = "presence", r = baseline_raster[[1]],
                         k = 5L, size = 100000, hexagon = TRUE, selection = "random",
                         iteration = 100L, balance = TRUE, presence_bg = TRUE,
                         seed = 42L, plot = FALSE, report = FALSE, progress = FALSE)
sampling_data[, fold := as.integer(spatial_cv$folds_ids)]
stopifnot(nrow(sampling_data) == 12705L, setequal(sampling_data$fold, 1:5))
