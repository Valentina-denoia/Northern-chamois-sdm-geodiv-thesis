# Stage 03 - Background sampling and spatial cross-validation folds (Sections 2.2.2 and 2.6)
#
# 10,000 background cells are drawn with set.seed(42) from the 187,558 complete
# modelling cells that contain no presence. Presences and background cells are
# assigned to five folds with blockCV::cv_spatial() using 100-km hexagonal blocks
# (random selection, 100 iterations, balanced presence/background, seed 42).
# The archived fold assignment is the reference used by every model; this stage
# regenerates it and records whether the regeneration is identical.
# Outputs: outputs/data/sampling/sampling_design.csv, cv_spatial_100km.rds,
#          outputs/tables/table_C1_fold_composition.csv and the verification log.

source(file.path("R", "functions", "setup.R"))
require_packages(c("sf", "blockCV"))
suppressPackageStartupMessages({ library(sf); library(blockCV) })
start_stage("03_sampling", "Background sampling and spatial folds")
sampling_dir <- output_file("data", "sampling")
dir.create(sampling_dir, recursive = TRUE, showWarnings = FALSE)

baseline_raster <- rast(archive_file("baseline_stack"))
sq_3km <- rast(archive_file("sq_3km"))
predictor_values <- cbind(values(baseline_raster[[BASELINE_PREDICTORS]], mat = TRUE),
                          values(sq_3km, mat = TRUE))
valid_ids <- which(rowSums(is.finite(predictor_values)) == ncol(predictor_values))
verify("complete modelling cells", PARAMS$n_complete_cells, length(valid_ids))

presence_file <- output_file("data", "occurrences", "presence_cells_2705.csv")
presence_cells <- if (file.exists(presence_file)) fread(presence_file) else read_archive_table("presence_cells")
verify("presence cells", PARAMS$expected_records[["presence_cells"]], nrow(presence_cells))
background_pool <- setdiff(valid_ids, presence_cells$cell_id)
verify("cells available for background sampling", 187558L, length(background_pool))

set.seed(PARAMS$seed)
background_ids <- sample(background_pool, PARAMS$n_background)
archived_background <- read_archive_table("background_cells")
verify("background cells equal archived background (same cells, same order)", TRUE,
       identical(as.integer(background_ids), as.integer(archived_background$cell_id)))

sampled_ids <- c(presence_cells$cell_id, background_ids)
sampled_xy <- xyFromCell(baseline_raster, sampled_ids)
sampling_data <- data.table(cell_id = sampled_ids, x_3035 = sampled_xy[, 1], y_3035 = sampled_xy[, 2],
                            presence = rep(c(1L, 0L), c(nrow(presence_cells), PARAMS$n_background)))

archived_design <- read_archive_table("sampling_folds")
verify("sampled cells and order equal archived design", TRUE,
       identical(as.integer(sampling_data$cell_id), as.integer(archived_design$cell_id)))

spatial_points <- st_as_sf(as.data.frame(sampling_data), coords = c("x_3035", "y_3035"),
                           crs = 3035, remove = FALSE)
cv <- PARAMS$cv
spatial_cv <- cv_spatial(x = spatial_points, column = "presence", r = baseline_raster[[1]],
                         k = cv$k, size = cv$size_m, hexagon = cv$hexagon,
                         selection = cv$selection, iteration = cv$iteration,
                         balance = cv$balance, presence_bg = cv$presence_bg,
                         seed = PARAMS$seed, plot = FALSE, report = FALSE, progress = FALSE)
regenerated_fold <- as.integer(spatial_cv$folds_ids)
saveRDS(spatial_cv, file.path(sampling_dir, "cv_spatial_100km_regenerated.rds"))

archived_cv <- readRDS(archive_file("cv_object"))
verify("archived cv_spatial object matches archived fold column", TRUE,
       identical(as.integer(archived_cv$folds_ids), as.integer(archived_design$fold)))
verify("regenerated folds equal archived folds", TRUE,
       identical(regenerated_fold, as.integer(archived_design$fold)), required = FALSE,
       note = paste("blockCV", packageVersion("blockCV"), "| sf", packageVersion("sf"),
                    "| the archived folds remain the reference for all models"))
verify("rows with a different regenerated fold", 0L,
       sum(regenerated_fold != as.integer(archived_design$fold)), required = FALSE)

# The archived assignment is used downstream.
sampling_data[, fold := as.integer(archived_design$fold)]
sampling_data[, regenerated_fold := regenerated_fold]
stable_ids <- presence_cells[stable_assignment == TRUE, cell_id]
sampling_data[, stable_assignment := presence == 1L & cell_id %in% stable_ids]
fwrite(sampling_data, file.path(sampling_dir, "sampling_design.csv"))
verify("rows in the sampling design", 12705L, nrow(sampling_data))

fold_composition <- sampling_data[, .(
  presences = sum(presence == 1L), stable_presences = sum(stable_assignment),
  stable_presences_pct = round(100 * sum(stable_assignment) / sum(presence == 1L), 1),
  background = sum(presence == 0L), total = .N), by = fold][order(fold)]
fwrite(fold_composition, output_file("tables", "table_C1_fold_composition.csv"))
verify("stable presences", PARAMS$expected_records[["stable_cells"]], sum(fold_composition$stable_presences))
verify("stable presences in fold 3 (75.5%)", 413L, fold_composition[fold == 3, stable_presences])

finish_stage()
