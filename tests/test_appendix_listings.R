# Checks that the revised Appendix A listings (docs/appendix_A/revised/) parse, and
# executes the listings that run in minutes, comparing their results with the
# archive. Listing A.2 (Alpine 1-km Sq with a per-block R function), A.3, A.7 and
# A.8 (refits behind FALSE switches) and A.5 (2,100 permutations) are parsed only;
# their computations are executed and verified by stages 02, 05, 08-09, 15 and 13.
# Usage, from the repository root: Rscript tests/test_appendix_listings.R

source(file.path("R", "functions", "setup.R"))
source(file.path("R", "functions", "models.R"))
listing_file <- function(n) file.path("docs", "appendix_A", "revised", sprintf("listing_A%d.R", n))
results <- data.frame(listing = paste0("A.", 1:9), parses = NA, executed = FALSE, check = "")

for (n in 1:9) results$parses[n] <- !inherits(try(parse(listing_file(n)), silent = TRUE), "try-error")

run_listing <- function(n, env) sys.source(listing_file(n), envir = env)
env <- new.env(parent = globalenv())

# A.1: screening, background and folds (identical to the archived design?)
run_listing(1, env)
archived_design <- read_archive_table("sampling_folds")
results$executed[1] <- TRUE
results$check[1] <- sprintf("cells and folds identical to archive: %s",
                            identical(as.integer(env$sampling_data$cell_id), as.integer(archived_design$cell_id)) &&
                              identical(as.integer(env$sampling_data$fold), as.integer(archived_design$fold)))

# A.3 defines scenarios and settings (refit switch FALSE); A.4 summarises the archived metrics.
run_listing(3, env)
results$executed[3] <- TRUE
results$check[3] <- "definitions only (run_model_refit = FALSE)"
run_listing(4, env)
results$executed[4] <- TRUE
results$check[4] <- sprintf("GLM C - A mean delta AUC = %.4f (thesis 0.0108)",
                            env$auc_summary[algorithm == "GLM" & scenario == "C_3km", mean_delta_auc])

# A.6: marginal responses from the archived full-data models.
run_listing(6, env)
archived_curves <- read_archive_table("marginal_curves")
results$executed[6] <- TRUE
results$check[6] <- sprintf("maximum difference from archived curves = %.2e",
                            max(abs(env$response_curves$mean_model_score - archived_curves$mean_score)))

# A.9: archive checks.
run_listing(9, env)
results$executed[9] <- TRUE
results$check[9] <- "all stopifnot() checks passed"

print(results)
write.csv(results, output_file("verification", "appendix_listings_test.csv"), row.names = FALSE)
stopifnot(all(results$parses))
