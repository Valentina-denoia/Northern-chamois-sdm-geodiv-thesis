
# Listing A.2 - Direct and moment-based detrended Sq
# Condensed from R/02_multiscale_roughness.R; functions in R/functions/roughness.R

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

sq_1km_block <- function(elevations) {
  if (length(elevations) != 100L || any(!is.finite(elevations))) return(NA_real_)
  sq_detrended(matrix(elevations, nrow = 10, byrow = TRUE))
}

dem_100m <- rast(archive_file("dem_100m"))
sq_1km <- aggregate(dem_100m, fact = 10, fun = sq_1km_block)
names(sq_1km) <- "Sq_detrended_1km"

focal_sum <- function(raster_layer, weights) {
  focal(raster_layer, w = weights, fun = "sum", na.rm = FALSE, fillvalue = NA)
}

sq_from_moments <- function(moment_stack, scale_km) {
  blocks <- as.integer(scale_km)
  n <- (blocks * 10L)^2
  offsets <- seq(-(blocks - 1) / 2, (blocks - 1) / 2) * 10
  weights <- matrix(1, blocks, blocks)
  row_weights <- outer(offsets, rep(1, blocks))
  column_weights <- outer(rep(1, blocks), offsets)
  sum_z <- focal_sum(moment_stack[[1]], weights)
  sum_z2 <- focal_sum(moment_stack[[2]], weights)
  sum_rz <- focal_sum(moment_stack[[3]], weights) + focal_sum(moment_stack[[1]], row_weights)
  sum_cz <- focal_sum(moment_stack[[4]], weights) + focal_sum(moment_stack[[1]], column_weights)
  denominator <- n * (n - 1) / 12
  variance <- (sum_z2 - sum_z^2 / n - sum_rz^2 / denominator -
               sum_cz^2 / denominator) / (n - 1)
  sqrt(ifel(variance < 0, 0, variance))
}

elevation_moments <- rast(archive_file("elevation_moments_1km"))
sq_multiscale <- lapply(c(3L, 5L, 9L), function(k) sq_from_moments(elevation_moments, k))
names(sq_multiscale) <- paste0("Sq_detrended_", c(3, 5, 9), "km")

# Independent comparison with 15 original DEM windows at each scale
# Direct plane fits on 60 windows are compared with the moment algebra and the archived surfaces in R/02.
# Historical validation summary: maximum absolute difference 1.473e-5 m across 60 window comparisons (DEM state of 15 November 2026).
