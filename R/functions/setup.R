# Shared set-up: repository paths, configuration, archive access, outputs and
# the verification log. Sourced at the top of every stage script.

Sys.setenv(LANGUAGE = "en")  # English console messages in the logs
suppressPackageStartupMessages({
  library(data.table)
  library(terra)
})

find_repository_root <- function() {
  candidates <- c(Sys.getenv("CHAMOIS_REPO_DIR", unset = ""), getwd(),
                  dirname(getwd()), dirname(dirname(getwd())))
  for (candidate in candidates[nzchar(candidates)]) {
    if (file.exists(file.path(candidate, "config", "parameters.R"))) {
      return(normalizePath(candidate, winslash = "/"))
    }
  }
  stop("Repository root not found: run the scripts from the repository root ",
       "or set the environment variable CHAMOIS_REPO_DIR.")
}

REPO_DIR <- find_repository_root()
source(file.path(REPO_DIR, "config", "parameters.R"))
source(file.path(REPO_DIR, "config", "run_options.R"))

local_paths_file <- file.path(REPO_DIR, "config", "local_paths.R")
if (file.exists(local_paths_file)) source(local_paths_file)

ARCHIVE_DIR <- Sys.getenv("CHAMOIS_ARCHIVE_DIR", unset = "")
if (!nzchar(ARCHIVE_DIR) && exists("LOCAL_ARCHIVE_DIR")) ARCHIVE_DIR <- LOCAL_ARCHIVE_DIR
if (!nzchar(ARCHIVE_DIR) || !dir.exists(ARCHIVE_DIR)) {
  stop("Archive folder not found. Create config/local_paths.R from ",
       "config/local_paths_template.R or set CHAMOIS_ARCHIVE_DIR.")
}

ARCHIVE_INDEX <- fread(file.path(REPO_DIR, "config", "archive_index.csv"))
COLUMN_DICTIONARY <- fread(file.path(REPO_DIR, "config", "column_dictionary.csv"))
OUTPUT_DIR <- file.path(REPO_DIR, "outputs")

# Absolute path of an archived input identified by its key in config/archive_index.csv.
archive_file <- function(key, must_exist = TRUE) {
  index_row <- which(ARCHIVE_INDEX[["key"]] == key)
  if (length(index_row) != 1L) stop("Unknown archive key: ", key)
  path <- file.path(ARCHIVE_DIR, ARCHIVE_INDEX[["archive_path"]][index_row])
  if (must_exist && !file.exists(path)) stop("Archived input missing for key '", key, "': ", path)
  path
}

# Rename archived column names to their English equivalents (in place).
translate_columns <- function(x) {
  if (!is.data.frame(x)) return(x)
  if (!is.data.table(x)) x <- as.data.table(x)
  present <- COLUMN_DICTIONARY[archive_column %in% names(x)]
  if (nrow(present) > 0L) setnames(x, present$archive_column, present$english_column)
  x
}

read_archive_table <- function(key, ...) translate_columns(fread(archive_file(key), ...))
read_archive_rds <- function(key) translate_columns(readRDS(archive_file(key)))
read_archive_file_table <- function(path, ...) translate_columns(fread(path, ...))

# Output path inside outputs/; parent folders are created when needed.
output_file <- function(...) {
  path <- file.path(OUTPUT_DIR, ...)
  for (folder in unique(dirname(path))) dir.create(folder, recursive = TRUE, showWarnings = FALSE)
  path
}

# Return a cached object if present, otherwise compute and store it (resumable runs).
cached_rds <- function(path, compute) {

  if (file.exists(path)) {
    message("Reusing archived object: ", basename(path))
    return(readRDS(path))
  }

  if (!identical(Sys.getenv("CHAMOIS_ALLOW_RECOMPUTE"), "TRUE")) {
    stop("Archived object unavailable; recomputation is disabled: ", path)
  }

  message("Computing new object: ", basename(path))

  value <- compute()

  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)

  saveRDS(value, path)

  value
}

log_message <- function(...) {
  cat(sprintf("[%s] %s\n", format(Sys.time(), "%H:%M:%S"), paste0(...)))
}

require_packages <- function(packages) {
  missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing) > 0L) stop("Install the missing packages: ", paste(missing, collapse = ", "))
  invisible(TRUE)
}

# ---- Verification log --------------------------------------------------------
# Each stage records its checks; finish_stage() writes them to
# outputs/verification/<stage>_checks.csv and stops if a required check failed.

.stage <- new.env()

start_stage <- function(stage_id, title) {

    if (!identical(stage_id, "17_thesis_consistency") &&
      !identical(Sys.getenv("CHAMOIS_ALLOW_RECOMPUTE"), "TRUE")) {
    stop("Analytical execution requires explicit authorisation in a separate working copy.")
  }
  .stage$id <- stage_id
  .stage$title <- title
  .stage$checks <- list()
  .stage$started <- Sys.time()
  log_message("STAGE ", stage_id, " - ", title)
  set.seed(PARAMS$seed)
  invisible(TRUE)
}

verify <- function(item, expected, observed, tolerance = 0, required = TRUE,
                   source = "", note = "") {
  expected_num <- suppressWarnings(as.numeric(expected))
  observed_num <- suppressWarnings(as.numeric(observed))
  numeric_pair <- length(expected_num) == length(observed_num) &&
    !anyNA(expected_num) && !anyNA(observed_num)
  if (numeric_pair) {
    difference <- max(abs(expected_num - observed_num))
    passed <- difference <= tolerance
  } else {
    difference <- NA_real_
    passed <- identical(as.character(expected), as.character(observed))
  }
  status <- if (passed) "PASS" else if (required) "FAIL" else "DIFFERENT"
  .stage$checks[[length(.stage$checks) + 1L]] <- data.table(
    stage = .stage$id, item = item,
    expected = paste(format(expected, digits = 10), collapse = "; "),
    observed = paste(format(observed, digits = 10), collapse = "; "),
    max_abs_difference = difference, tolerance = tolerance,
    status = status, source = source, note = note)
  log_message(sprintf("  %-9s %s", status, item))
  invisible(passed)
}

finish_stage <- function(stop_on_failure = TRUE) {
  checks <- rbindlist(.stage$checks)
  path <- output_file("verification", paste0(.stage$id, "_checks.csv"))
  if (nrow(checks) > 0L) fwrite(checks, path) else if (file.exists(path)) file.remove(path)
  minutes <- as.numeric(difftime(Sys.time(), .stage$started, units = "mins"))
  n_fail <- sum(checks$status == "FAIL")
  log_message(sprintf("STAGE %s finished in %.1f min: %d checks, %d failed",
                      .stage$id, minutes, nrow(checks), n_fail))
  if (stop_on_failure && n_fail > 0L) {
    stop("Stage ", .stage$id, " has failed checks; see ", path)
  }
  invisible(checks)
}
