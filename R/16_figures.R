# Stage 16 - Figures 4-11 of the thesis (docs/figures.md documents each figure)
#
# Every figure is drawn from tables and rasters produced by stages 00-15 (or,
# where a stage was not run, from the archived equivalents). Figures 1-3 are a
# photograph, a hand-drawn workflow diagram and third-party maps; they are not
# computational outputs (see docs/figures.md).
# Colours: categorical slots in fixed order (GLM blue, GAM orange, RF aqua; folds
# 1-5 take slots 1-5), single-hue sequential ramps, blue-grey-red diverging scale.
# Outputs: outputs/figures/figure_<n>_*.png (300 dpi) and the verification log.

source(file.path("R", "functions", "setup.R"))
require_packages(c("ggplot2", "sf", "patchwork", "scales"))
suppressPackageStartupMessages({ library(ggplot2); library(sf); library(patchwork) })
start_stage("16_figures", "Thesis figures 4-11")
figure_dir <- output_file("figures")
dir.create(figure_dir, recursive = TRUE, showWarnings = FALSE)

palette_categorical <- c("#2a78d6", "#eb6834", "#1baf7a", "#eda100", "#e87ba4")
algorithm_colours <- setNames(palette_categorical[1:3], ALGORITHMS)
fold_colours <- setNames(palette_categorical[1:5], as.character(FOLDS))
sequential_ramp <- c("#cde2fb", "#86b6ef", "#3987e5", "#1c5cab", "#0d366b")
diverging_ramp <- c("#1c5cab", "#86b6ef", "#f0efec", "#ef9a93", "#c22f2f")
ink <- "#0b0b0b"
muted <- "#898781"

theme_thesis <- function() {
  theme_minimal(base_size = 9) +
    theme(panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = "#e1e0d9", linewidth = 0.25),
          axis.text = element_text(colour = "#52514e"), strip.text = element_text(face = "bold", colour = ink),
          legend.position = "bottom", plot.title = element_text(face = "bold", size = 9))
}
theme_map <- function() {
  theme_void(base_size = 8) + theme(legend.position = "bottom", plot.title = element_text(face = "bold", size = 8),
                                    legend.key.width = unit(1.2, "cm"), legend.key.height = unit(0.25, "cm"))
}
save_figure <- function(plot, name, width, height) {
  path <- file.path(figure_dir, name)
  ggsave(path, plot, width = width, height = height, dpi = 300, bg = "white")
verify(paste("Figure file created:", name), TRUE,
       file.exists(path),
       note = "File-generation check; not a scientific validation of graphical content.")
}
table_or_archive <- function(file, key) {
  path <- output_file("tables", file)
  if (file.exists(path)) fread(path) else read_archive_table(key)
}
raster_frame <- function(r, name = "value") {
  frame <- as.data.frame(r, xy = TRUE, na.rm = TRUE)
  names(frame)[3] <- name
  frame
}

perimeter <- st_as_sf(aggregate(vect(archive_file("alpine_perimeter"))))
model_data <- readRDS(output_file("data", "model_dataset.rds"))
borders <- tryCatch({
  countries <- rnaturalearth::ne_countries(scale = 50, continent = "Europe", returnclass = "sf")
  st_crop(st_transform(countries, 3035), st_bbox(st_buffer(perimeter, 60000)))
}, error = function(e) NULL)
base_layers <- function() {
  list(if (!is.null(borders)) geom_sf(data = borders, fill = NA, colour = "#c3c2b7", linewidth = 0.2),
       geom_sf(data = perimeter, fill = NA, colour = ink, linewidth = 0.3))
}

# ---- Figure 4: occupied cells and an enlarged example of aggregation -------------
presences <- fread(output_file("data", "occurrences", "presence_cells_2705.csv"))
records <- fread(output_file("data", "occurrences", "retained_records_500m.csv"))
panel_a <- ggplot() + base_layers() +
  geom_point(data = presences, aes(x_3035, y_3035), size = 0.25, colour = palette_categorical[1]) +
  coord_sf(crs = 3035, expand = FALSE) + theme_map() + labs(title = "(a) 2,705 occupied 1-km cells")
focus <- presences[which.max(n_records_in_cell)]
window_m <- 3000
in_window <- function(dt, x, y) dt[abs(get(x) - focus$x_3035) <= window_m & abs(get(y) - focus$y_3035) <= window_m]
cells_window <- in_window(presences, "x_3035", "y_3035")
records_window <- in_window(records, "x_3035", "y_3035")
grid_lines <- seq(focus$x_3035 - window_m - 500, focus$x_3035 + window_m + 500, by = 1000)
grid_lines_y <- seq(focus$y_3035 - window_m - 500, focus$y_3035 + window_m + 500, by = 1000)
panel_b <- ggplot() +
  geom_tile(data = cells_window, aes(x_3035, y_3035), width = 1000, height = 1000, fill = "#cde2fb", colour = NA) +
  geom_vline(xintercept = grid_lines, colour = "#c3c2b7", linewidth = 0.2) +
  geom_hline(yintercept = grid_lines_y, colour = "#c3c2b7", linewidth = 0.2) +
  geom_point(data = records_window, aes(x_3035, y_3035), size = 0.6, colour = muted) +
  geom_point(data = records_window[gbifID %in% cells_window$gbifID], aes(x_3035, y_3035), shape = 21,
             fill = palette_categorical[1], colour = ink, size = 1.6, stroke = 0.3) +
  geom_text(data = cells_window, aes(x_3035 - 380, y_3035 + 330, label = n_records_in_cell),
            size = 2.2, colour = "#52514e", hjust = 0) +
  coord_equal(xlim = range(grid_lines), ylim = range(grid_lines_y), expand = FALSE) + theme_map() +
  labs(title = "(b) Aggregation example (7 x 7 km)",
       subtitle = "Shaded: occupied cells; grey: records;\nblue: retained record; number: records per cell")
save_figure(panel_a + panel_b + plot_layout(widths = c(2.2, 1)), "figure_4_occurrence_cells.png", 7.5, 3.8)

# ---- Figure 5: Sq at four window sizes (common scale) -----------------------------
sq_paths <- output_file("data", "roughness", sprintf("Sq_detrended_%dkm.tif", PARAMS$roughness_windows_km))
sq_stack <- rast(sq_paths)
names(sq_stack) <- sprintf("(%s) %d km", LETTERS[1:4], PARAMS$roughness_windows_km)
sq_frame <- melt(as.data.table(as.data.frame(sq_stack, xy = TRUE, na.rm = TRUE)), id.vars = c("x", "y"),
                 variable.name = "window", value.name = "Sq")
sq_limit <- quantile(sq_frame$Sq, 0.995, names = FALSE)
figure_5 <- ggplot(sq_frame, aes(x, y, fill = Sq)) + geom_raster() + facet_wrap(~window, ncol = 2) +
  scale_fill_gradientn(colours = sequential_ramp, limits = c(0, sq_limit), oob = scales::squish,
                       name = "Detrended Sq (m)") +
  coord_equal(expand = FALSE) + theme_map()
save_figure(figure_5, "figure_5_roughness_sq.png", 7.5, 5.6)

# ---- Figure 6: five spatial folds with 100-km hexagonal blocks --------------------
blocks <- readRDS(archive_file("cv_object"))$blocks
figure_6 <- ggplot() + base_layers() +
  geom_sf(data = blocks, fill = NA, colour = "#c3c2b7", linewidth = 0.2) +
  geom_point(data = model_data[presence == 0L], aes(x_3035, y_3035, colour = factor(fold)), size = 0.15, alpha = 0.5) +
  geom_point(data = model_data[presence == 1L], aes(x_3035, y_3035, colour = factor(fold)), size = 0.45) +
  scale_colour_manual(values = fold_colours, name = "Fold") +
  coord_sf(crs = 3035, xlim = st_bbox(perimeter)[c(1, 3)], ylim = st_bbox(perimeter)[c(2, 4)]) + theme_map() +
  guides(colour = guide_legend(override.aes = list(size = 2)))
save_figure(figure_6, "figure_6_spatial_folds.png", 7, 4.6)

# ---- Figure 7: paired AUC differences, scenarios B-E minus A ----------------------
paired <- table_or_archive("figure_7_paired_delta_auc_by_fold.csv", "metrics_75")
if (!"delta_auc" %in% names(paired)) stop("Run stage 05 before drawing Figure 7.")
paired[, `:=`(algorithm = factor(algorithm, ALGORITHMS), scenario = factor(scenario, c("B_1km", "C_3km", "D_5km", "E_9km")))]
paired_means <- paired[, .(delta_auc = mean(delta_auc)), by = .(algorithm, scenario)]
figure_7 <- ggplot(paired, aes(scenario, delta_auc)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = muted, linewidth = 0.3) +
  geom_line(aes(group = fold), colour = "#c3c2b7", linewidth = 0.4) +
  geom_line(data = paired_means, aes(group = algorithm, colour = algorithm), linewidth = 1) +
  geom_point(data = paired_means, aes(colour = algorithm), size = 2) +
  facet_wrap(~algorithm, nrow = 1) + scale_colour_manual(values = algorithm_colours, guide = "none") +
  scale_x_discrete(labels = c("B (1 km)", "C (3 km)", "D (5 km)", "E (9 km)")) +
  labs(x = "Roughness scenario", y = "Paired AUC difference (scenario - A)") + theme_thesis()
save_figure(figure_7, "figure_7_paired_delta_auc.png", 7.5, 3.2)

# ---- Figure 8: permutation importance (scenario C, 20 repetitions) ----------------
importance <- fread(output_file("tables", "figure_8_importance_summary.csv"))
importance[, algorithm := factor(algorithm, ALGORITHMS)]
importance[, predictor := factor(predictor, rev(SCENARIOS$C_3km))]
figure_8 <- ggplot(importance, aes(mean_importance, predictor, colour = algorithm)) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = muted, linewidth = 0.3) +
  geom_errorbarh(aes(xmin = mean_importance - sd_between_folds, xmax = mean_importance + sd_between_folds),
                 height = 0, linewidth = 0.5) +
  geom_point(size = 2) + facet_wrap(~algorithm, nrow = 1) +
  scale_colour_manual(values = algorithm_colours, guide = "none") +
  labs(x = "Mean decrease in held-out AUC (+- 1 SD across folds)", y = NULL) + theme_thesis()
save_figure(figure_8, "figure_8_permutation_importance.png", 7.5, 3.2)

# ---- Figure 9: marginal responses to Sq at 3 km ------------------------------------
curves <- fread(output_file("tables", "figure_9_marginal_responses.csv"))
curves[, algorithm := factor(algorithm, ALGORITHMS)]
labels_end <- curves[, .SD[.N], by = algorithm]
figure_9 <- ggplot(curves, aes(Sq_detrended_3km, mean_score, colour = algorithm)) +
  geom_line(linewidth = 0.8) +
  geom_text(data = labels_end, aes(label = algorithm), hjust = -0.2, size = 3, colour = ink) +
  scale_colour_manual(values = algorithm_colours, name = "Algorithm") +
  scale_x_continuous(expand = expansion(mult = c(0.02, 0.1))) +
  labs(x = "Detrended Sq at 3 km (m)", y = "Mean predicted score") + theme_thesis()
save_figure(figure_9, "figure_9_marginal_responses.png", 5, 3.4)

# ---- Figure 10: scenario A, scenario C and C - A for each algorithm ----------------
map_dir <- output_file("maps")
colour_limit <- fread(output_file("tables", "figure_10_colour_scale.csv"))$limit
score_frames <- rbindlist(lapply(ALGORITHMS, function(algorithm) rbindlist(lapply(c("A_Baseline", "C_3km"), function(scenario) {
  frame <- raster_frame(rast(file.path(map_dir, sprintf("%s_%s_full_data.tif", algorithm, scenario))), "score")
  data.table(frame, algorithm = algorithm, scenario = scenario)
}))))
difference_frames <- rbindlist(lapply(ALGORITHMS, function(algorithm) {
  data.table(raster_frame(rast(file.path(map_dir, sprintf("%s_C_minus_A.tif", algorithm))), "difference"),
             algorithm = algorithm)
}))
score_limits <- c(0, max(score_frames$score))
map_panels <- list()
for (algorithm_i in ALGORITHMS) {
  for (scenario_i in c("A_Baseline", "C_3km")) {
    map_panels[[length(map_panels) + 1L]] <- ggplot(score_frames[algorithm == algorithm_i & scenario == scenario_i],
                                                     aes(x, y, fill = score)) + geom_raster() +
      scale_fill_gradientn(colours = sequential_ramp, limits = score_limits, name = "Predicted score") +
      coord_equal(expand = FALSE) + theme_map() + labs(title = sprintf("%s - scenario %s", algorithm_i, substr(scenario_i, 1, 1)))
  }
  map_panels[[length(map_panels) + 1L]] <- ggplot(difference_frames[algorithm == algorithm_i], aes(x, y, fill = difference)) +
    geom_raster() +
    scale_fill_gradientn(colours = diverging_ramp, limits = c(-colour_limit, colour_limit), oob = scales::squish,
                         name = "C - A") +
    coord_equal(expand = FALSE) + theme_map() + labs(title = sprintf("%s - difference C - A", algorithm_i))
}
figure_10 <- wrap_plots(map_panels, ncol = 3, guides = "collect") +
  plot_annotation(tag_levels = list(letters[1:9])) & theme(legend.position = "bottom")
save_figure(figure_10, "figure_10_prediction_maps_A_C.png", 9, 7.5)

# ---- Figure 11: RF fold mean and between-fold SD -----------------------------------
rf_mean <- raster_frame(rast(file.path(map_dir, "RF_C_3km_CVfold_mean.tif")), "value")
rf_sd <- raster_frame(rast(file.path(map_dir, "RF_C_3km_CVfold_SD.tif")), "value")
figure_11 <- (ggplot(rf_mean, aes(x, y, fill = value)) + geom_raster() +
                scale_fill_gradientn(colours = sequential_ramp, name = "Mean score") + coord_equal(expand = FALSE) +
                theme_map() + labs(title = "(a) Mean of five fold-fitted RF models")) +
  (ggplot(rf_sd, aes(x, y, fill = value)) + geom_raster() +
     scale_fill_gradientn(colours = sequential_ramp, name = "Standard deviation") + coord_equal(expand = FALSE) +
     theme_map() + labs(title = "(b) Between-fold standard deviation"))
save_figure(figure_11, "figure_11_rf_between_fold_variability.png", 9, 3.6)

finish_stage()
