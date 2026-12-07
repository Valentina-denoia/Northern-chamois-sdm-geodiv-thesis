# Detrended root-mean-square roughness (Sq) following the geodiv definition:
# the sample standard deviation of elevation residuals after removing a
# least-squares plane fitted to the window (Smith et al., 2021).

# Direct calculation for one square window of elevations (matrix, rows = DEM rows).
sq_detrended <- function(elevation_window) {
  stopifnot(is.matrix(elevation_window), all(is.finite(elevation_window)))
  side <- nrow(elevation_window)
  stopifnot(side == ncol(elevation_window), side >= 2L)
  positions <- seq(-(side - 1) / 2, (side - 1) / 2)
  row_position <- rep(positions, each = side)
  column_position <- rep(positions, times = side)
  fit <- lm.fit(cbind(1, row_position, column_position), as.numeric(t(elevation_window)))
  stopifnot(fit$rank == 3L)
  sd(fit$residuals)
}

# Root-mean-square deviation from the window mean without plane removal
# (RAW control predictor, Table 7): sample standard deviation of elevations.
sq_undetrended <- function(elevation_window) {
  stopifnot(all(is.finite(elevation_window)))
  sd(as.numeric(elevation_window))
}

# Block function for terra::aggregate(): 1-km Sq from the 10 x 10 cells of a block.
sq_1km_block <- function(elevations) {
  if (length(elevations) != 100L || any(!is.finite(elevations))) return(NA_real_)
  sq_detrended(matrix(elevations, nrow = 10, byrow = TRUE))
}

# Block function for terra::aggregate(): the four within-block moments of a
# 10 x 10 block, with row and column positions centred on the block (-4.5 ... 4.5).
block_moments <- function(elevations) {
  if (length(elevations) != 100L || any(!is.finite(elevations))) return(rep(NA_real_, 4))
  row_position <- rep(seq(-4.5, 4.5), each = 10)
  column_position <- rep(seq(-4.5, 4.5), times = 10)
  c(sum(elevations), sum(elevations^2), sum(elevations * row_position),
    sum(elevations * column_position))
}

focal_sum <- function(raster_layer, weights) {
  terra::focal(raster_layer, w = weights, fun = "sum", na.rm = FALSE, fillvalue = NA)
}

# Detrended Sq over windows of scale_km x scale_km blocks from the moment stack.
# Block moments are shifted to the window centre with offsets in 100-m cell
# units; the residual sum of squares of the plane fit is
#   S_zz - S_z^2 / N - S_rz^2 / S_rr - S_cz^2 / S_cc,
# with S_rr = S_cc = N (N - 1) / 12 for a complete square window of N = s^2 cells.
sq_from_moments <- function(moment_stack, scale_km) {
  blocks <- as.integer(scale_km)
  cells_per_block <- PARAMS$cells_per_km
  n <- (blocks * cells_per_block)^2
  offsets <- seq(-(blocks - 1) / 2, (blocks - 1) / 2) * cells_per_block
  if (blocks == 1L) {
    # A single 1-km block: the window sums are the block moments themselves.
    sum_z <- moment_stack[[1]]
    sum_z2 <- moment_stack[[2]]
    sum_rz <- moment_stack[[3]]
    sum_cz <- moment_stack[[4]]
  } else {
    weights <- matrix(1, blocks, blocks)
    row_weights <- outer(offsets, rep(1, blocks))
    column_weights <- outer(rep(1, blocks), offsets)
    sum_z <- focal_sum(moment_stack[[1]], weights)
    sum_z2 <- focal_sum(moment_stack[[2]], weights)
    sum_rz <- focal_sum(moment_stack[[3]], weights) + focal_sum(moment_stack[[1]], row_weights)
    sum_cz <- focal_sum(moment_stack[[4]], weights) + focal_sum(moment_stack[[1]], column_weights)
  }
  denominator <- n * (n - 1) / 12
  variance <- (sum_z2 - sum_z^2 / n - sum_rz^2 / denominator - sum_cz^2 / denominator) / (n - 1)
  result <- sqrt(terra::ifel(variance < 0, 0, variance))
  names(result) <- paste0("Sq_detrended_", scale_km, "km")
  result
}

# Moment-based Sq for one elevation window held in memory: the window is split
# into 10 x 10 blocks, block moments are computed with block_moments() and the
# same algebra as sq_from_moments() is applied. Used to check the algebra
# against sq_detrended() on identical elevations.
sq_from_window_moments <- function(elevation_window) {
  side <- nrow(elevation_window)
  cells <- PARAMS$cells_per_km
  blocks <- side / cells
  offsets <- seq(-(blocks - 1) / 2, (blocks - 1) / 2) * cells
  totals <- c(z = 0, z2 = 0, rz = 0, cz = 0)
  for (i in seq_len(blocks)) {
    for (j in seq_len(blocks)) {
      block <- elevation_window[(i - 1) * cells + 1:cells, (j - 1) * cells + 1:cells]
      m <- block_moments(as.numeric(t(block)))
      totals <- totals + c(m[1], m[2], m[3] + m[1] * offsets[i], m[4] + m[1] * offsets[j])
    }
  }
  n <- side^2
  denominator <- n * (n - 1) / 12
  variance <- (totals[["z2"]] - totals[["z"]]^2 / n - totals[["rz"]]^2 / denominator -
                 totals[["cz"]]^2 / denominator) / (n - 1)
  sqrt(max(variance, 0))
}

# Fast block moments for a whole DEM with terra's compiled aggregation; gives
# the same four layers as aggregate(dem, 10, block_moments).
fast_block_moments <- function(dem, filename = "") {
  cells <- PARAMS$cells_per_km
  row_position <- ((terra::init(dem, "row") - 1) %% cells) - (cells - 1) / 2
  column_position <- ((terra::init(dem, "col") - 1) %% cells) - (cells - 1) / 2
  layers <- c(dem, dem^2, dem * row_position, dem * column_position)
  moments <- terra::aggregate(layers, fact = cells, fun = "sum", na.rm = FALSE,
                              filename = filename, overwrite = TRUE, wopt = list(datatype = "FLT8S"))
  names(moments) <- c("sum_z", "sum_z2", "sum_row_z", "sum_column_z")
  moments
}

# Elevation window (rows x columns of the 100-m DEM) centred on a 1-km cell.
dem_window <- function(dem_100m, x, y, scale_km) {
  half_width <- scale_km * 1000 / 2
  window <- terra::crop(dem_100m, terra::ext(x - half_width, x + half_width,
                                             y - half_width, y + half_width), snap = "near")
  side <- scale_km * PARAMS$cells_per_km
  if (nrow(window) != side || ncol(window) != side) return(NULL)
  terra::as.matrix(window, wide = TRUE)
}
