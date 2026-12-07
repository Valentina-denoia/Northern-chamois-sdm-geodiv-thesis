
# Listing A.9 - Core verification and comparison calls

library(data.table)
source(file.path("R", "functions", "setup.R"))  # archive keys are listed in config/archive_index.csv
d <- read_archive_rds("model_dataset_controls")
reference <- read_archive_table("metrics_75")
stopifnot(nrow(d) == 12705L, nrow(reference) == 75L)
stopifnot(sum(d$presence == 1L) == 2705L, sum(d$presence == 0L) == 10000L)
cv <- readRDS(archive_file("cv_diagnostics"))
stopifnot(cv$n_folds == 5L, nrow(cv$distances) == 5L, nrow(cv$novelty) == 5L)
k <- read_archive_table("gam_kcheck")
k[, review := is.finite(k_index) & is.finite(p_value) & k_index < 1 & p_value < 0.05]
stopifnot(nrow(k) == 170L, sum(k$review) == 11L)
paired_cbi <- dcast(reference[scenario %in% c("A_Baseline", "C_3km")],
                    algorithm + fold ~ scenario, value.var = "cbi")
paired_cbi[, delta_cbi := C_3km - A_Baseline]
stopifnot(nrow(paired_cbi) == 15L, all(is.finite(paired_cbi$delta_cbi)))
print(paired_cbi[, .(mean_delta_cbi = mean(delta_cbi), sd_delta_cbi = sd(delta_cbi)), by = algorithm])
# Complete workflow and all checks: Rscript run_pipeline.R (stages R/00-R/17).
