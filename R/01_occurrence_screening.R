# Stage 01 - GBIF occurrence screening and aggregation to 1-km cells (Table 1)
#
# 379,264 downloaded records -> 25,006 (species, 2000-2020, valid coordinates,
# uncertainty <= 500 m) -> 24,254 (inside the modelling domain with valid
# elevation) -> 24,251 (COUNTRY_COORDINATE_MISMATCH removed) -> 2,705 cells.
# One record per occupied cell is retained, preferring records whose uncertainty
# circle lies entirely inside the cell ("stable assignment", 1,880 cells).
# Outputs: outputs/data/occurrences/*.csv, outputs/tables/table_1_occurrence_filtering.csv,
#          outputs/tables/table_C9_gbif_countries.csv and the verification log.

source(file.path("R", "functions", "setup.R"))
start_stage("01_occurrences", "GBIF occurrence screening")
occurrence_dir <- output_file("data", "occurrences")
dir.create(occurrence_dir, recursive = TRUE, showWarnings = FALSE)

baseline_raster <- rast(archive_file("baseline_stack"))
gbif_columns <- c("gbifID", "occurrenceID", "species", "infraspecificEpithet", "taxonRank",
                  "year", "eventDate", "decimalLongitude", "decimalLatitude",
                  "coordinateUncertaintyInMeters", "countryCode", "datasetKey", "datasetName",
                  "basisOfRecord", "occurrenceStatus", "issue", "hasGeospatialIssues")
records <- fread(archive_file("gbif_raw"), sep = "\t", select = gbif_columns,
                 colClasses = list(character = c("gbifID", "issue")))
verify("records in the GBIF download", PARAMS$expected_records[["downloaded"]], nrow(records))

# Screening rules of Table 1 applied with a given maximum coordinate uncertainty.
screen_occurrences <- function(records, max_uncertainty) {
  taxon <- trimws(tolower(as.character(records$species)))
  record_year <- as.numeric(records$year)
  longitude <- as.numeric(records$decimalLongitude)
  latitude <- as.numeric(records$decimalLatitude)
  uncertainty <- as.numeric(records$coordinateUncertaintyInMeters)
  eligible <- !is.na(taxon) & taxon == PARAMS$species_name & is.finite(record_year) &
    record_year >= PARAMS$first_year & record_year <= PARAMS$last_year &
    is.finite(longitude) & is.finite(latitude) & abs(longitude) <= 180 & abs(latitude) <= 90 &
    !(longitude == 0 & latitude == 0) &
    is.finite(uncertainty) & uncertainty >= 0 & uncertainty <= max_uncertainty
  eligible[is.na(eligible)] <- FALSE
  candidates <- copy(records[which(eligible)])
  n_screened <- nrow(candidates)

  points <- vect(data.frame(longitude = longitude[eligible], latitude = latitude[eligible]),
                 geom = c("longitude", "latitude"), crs = "EPSG:4326")
  xy <- crds(project(points, crs(baseline_raster)))
  candidates[, `:=`(cell_id = cellFromXY(baseline_raster, xy), x_3035 = xy[, 1], y_3035 = xy[, 2])]
  # A coordinate matrix returns a data frame without an ID column (terra >= 1.8).
  elevation <- terra::extract(baseline_raster[["Elevation_m"]], xy)[[1]]
  inside <- !is.na(candidates$cell_id) & is.finite(elevation)
  candidates <- candidates[inside]
  n_in_domain <- nrow(candidates)

  issues <- fifelse(is.na(candidates$issue), "", as.character(candidates$issue))
  candidates[, country_mismatch := grepl(paste0("(^|;)", PARAMS$excluded_issue_flag, "(;|$)"), issues)]
  excluded <- candidates[country_mismatch == TRUE]
  candidates <- candidates[country_mismatch == FALSE]

  x_offset <- (candidates$x_3035 - xmin(baseline_raster)) %% PARAMS$grid_resolution_m
  y_offset <- (candidates$y_3035 - ymin(baseline_raster)) %% PARAMS$grid_resolution_m
  edge_distance <- pmin(x_offset, PARAMS$grid_resolution_m - x_offset,
                        y_offset, PARAMS$grid_resolution_m - y_offset)
  candidates[, `:=`(
    edge_distance_m = edge_distance,
    stable_assignment = as.numeric(coordinateUncertaintyInMeters) <= edge_distance,
    stability_margin_m = edge_distance - as.numeric(coordinateUncertaintyInMeters))]
  setorderv(candidates, c("cell_id", "stable_assignment", "coordinateUncertaintyInMeters",
                          "stability_margin_m", "gbifID"), order = c(1L, -1L, 1L, -1L, 1L))
  cell_summary <- candidates[, .(n_records_in_cell = .N, n_datasets_in_cell = uniqueN(datasetKey)),
                             by = cell_id]
  presence_cells <- merge(candidates[, .SD[1], by = cell_id], cell_summary, by = "cell_id")
  cell_xy <- xyFromCell(baseline_raster, presence_cells$cell_id)
  presence_cells[, `:=`(cell_x_3035 = cell_xy[, 1], cell_y_3035 = cell_xy[, 2])]
  list(records = candidates, presence_cells = presence_cells, excluded = excluded,
       counts = c(screened = n_screened, in_domain = n_in_domain,
                  retained = nrow(candidates), presence_cells = nrow(presence_cells),
                  stable_cells = sum(presence_cells$stable_assignment)))
}

result <- screen_occurrences(records, PARAMS$max_uncertainty_m)
expected <- PARAMS$expected_records
for (step in names(result$counts)) {
  verify(paste("Table 1:", step), expected[[step]], result$counts[[step]])
}

retained <- result$records
presence_cells <- result$presence_cells
fwrite(retained[, !c("country_mismatch")], file.path(occurrence_dir, "retained_records_500m.csv"))
fwrite(presence_cells[, .(cell_id, x_3035 = cell_x_3035, y_3035 = cell_y_3035, gbifID,
                          occurrenceID, eventDate, decimalLongitude, decimalLatitude, countryCode,
                          datasetKey, coordinateUncertaintyInMeters, edge_distance_m,
                          stability_margin_m, stable_assignment, n_records_in_cell,
                          n_datasets_in_cell)],
       file.path(occurrence_dir, "presence_cells_2705.csv"))
fwrite(result$excluded[, .(gbifID, countryCode, decimalLongitude, decimalLatitude, issue)],
       file.path(occurrence_dir, "excluded_country_coordinate_mismatch.csv"))

# ---- Comparison with the archived occurrence files -------------------------
archived_records <- read_archive_table("gbif_filtered_records", colClasses = list(character = "gbifID"))
archived_cells <- read_archive_table("presence_cells", colClasses = list(character = "gbifID"))
archived_stable <- read_archive_table("stable_presence_cells")
verify("retained record identifiers equal archived records", TRUE,
       setequal(retained$gbifID, archived_records[inside_model_domain == TRUE | is.na(inside_model_domain), gbifID]) ||
         setequal(retained$gbifID, archived_records$gbifID), required = FALSE,
       note = "archived file may include records outside the domain flagged by inside_model_domain")
verify("presence cell identifiers equal archived cells", TRUE,
       setequal(presence_cells$cell_id, archived_cells$cell_id))
comparison <- merge(presence_cells[, .(cell_id, gbifID, stable_assignment)],
                    archived_cells[, .(cell_id, archived_gbifID = gbifID,
                                       archived_stable = stable_assignment)], by = "cell_id")
verify("representative record per cell equals archived choice", 0,
       sum(comparison$gbifID != comparison$archived_gbifID))
verify("stable cells equal archived stable cells", TRUE,
       setequal(presence_cells[stable_assignment == TRUE, cell_id], archived_stable$cell_id))

# ---- Descriptive checks reported in Section 2.2 and Appendix C -------------
in_domain_flags <- rbind(retained, result$excluded, fill = TRUE)
verify("records with hasGeospatialIssues = TRUE among the 24,254 in-domain records", 3L,
       sum(as.logical(in_domain_flags$hasGeospatialIssues), na.rm = TRUE), required = FALSE,
       note = "Checks whether the GBIF geospatial-issue flag coincides with the country mismatch")
verify("records flagged COUNTRY_COORDINATE_MISMATCH that also have hasGeospatialIssues", 3L,
       sum(as.logical(result$excluded$hasGeospatialIssues), na.rm = TRUE), required = FALSE)
cartusiana <- retained[tolower(infraspecificEpithet) == "cartusiana"]
verify("records identified as R. r. cartusiana", 4L, nrow(cartusiana))
verify("cells with R. r. cartusiana records", 3L, uniqueN(cartusiana$cell_id))

record_types <- retained[, .(n_records = .N, n_cells = uniqueN(cell_id)), by = basisOfRecord][order(-n_records)]
verify("human observations", 24239L, record_types[basisOfRecord == "HUMAN_OBSERVATION", n_records])
verify("preserved specimens", 9L, record_types[basisOfRecord == "PRESERVED_SPECIMEN", n_records])

countries <- retained[, .(n_records = .N, n_cells_with_records = uniqueN(cell_id),
                          n_datasets = uniqueN(datasetKey)), by = countryCode][order(-n_records)]
countries[, records_pct := round(100 * n_records / sum(n_records), 2)]
fwrite(countries, output_file("tables", "table_C9_gbif_countries.csv"))
archived_countries <- read_archive_table("gbif_countries")
setnames(archived_countries, c("countryCode", "n_records", "n_cells_with_records", "n_datasets"))
country_check <- merge(countries, archived_countries, by = "countryCode", suffixes = c("", "_archived"))
verify("Table C.9 country counts equal archived table", 0,
       max(abs(as.matrix(country_check[, .(n_records - n_records_archived,
                                           n_cells_with_records - n_cells_with_records_archived,
                                           n_datasets - n_datasets_archived)]))))
datasets <- retained[, .(n_records = .N, n_cells = uniqueN(cell_id)), by = datasetKey][order(-n_records)]
verify("records in the largest dataset", 13169L, datasets$n_records[1])
verify("cells of the largest dataset", 480L, datasets$n_cells[1])
verify("contributing datasets", uniqueN(read_archive_table("gbif_datasets")$datasetKey), nrow(datasets))

# 25-km concentration of presence cells (descriptive; no thinning).
unit_size <- 25000
presence_cells[, `:=`(unit_x = floor((cell_x_3035 - xmin(baseline_raster)) / unit_size),
                      unit_y = floor((cell_y_3035 - ymin(baseline_raster)) / unit_size))]
units <- presence_cells[, .N, by = .(unit_x, unit_y)][order(-N)]
verify("occupied 25-km units", 250L, nrow(units), required = FALSE,
       note = "depends on the origin of the 25-km grid")
verify("share of presence cells in the ten most occupied 25-km units", 0.197781885,
       sum(units$N[1:10]) / nrow(presence_cells), tolerance = 1e-6, required = FALSE)

# ---- Uncertainty-threshold sensitivity (Section 2.2) ------------------------
threshold_summary <- rbindlist(lapply(PARAMS$uncertainty_thresholds_m, function(threshold) {
  counts <- if (threshold == PARAMS$max_uncertainty_m) result$counts else
    screen_occurrences(records, threshold)$counts
  data.table(max_uncertainty_m = threshold, retained_records = counts[["retained"]],
             presence_cells = counts[["presence_cells"]])
}))
fwrite(threshold_summary, output_file("tables", "uncertainty_threshold_sensitivity.csv"))
verify("250-m threshold: records and cells", c(24038, 2551),
       unlist(threshold_summary[max_uncertainty_m == 250, .(retained_records, presence_cells)]))
verify("1000-m threshold: records and cells", c(37204, 3056),
       unlist(threshold_summary[max_uncertainty_m == 1000, .(retained_records, presence_cells)]))

table_1 <- data.table(
  processing_stage = c("GBIF download", "Initial screening", "Geographical screening",
                       "Geographical quality control", "Spatial aggregation"),
  selection_criterion = c("Original occurrence archive",
                          "R. rupicapra, 2000-2020, valid coordinates, uncertainty <= 500 m",
                          "Within the modelling domain and valid elevation coverage",
                          "Exclusion of COUNTRY_COORDINATE_MISMATCH",
                          "One presence per 1-km grid cell"),
  retained = c(nrow(records), result$counts[c("screened", "in_domain", "retained", "presence_cells")]),
  unit = c(rep("records", 4), "cells"))
fwrite(table_1, output_file("tables", "table_1_occurrence_filtering.csv"))

finish_stage()
