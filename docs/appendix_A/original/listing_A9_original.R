	
	# Listing A.9 - Core verification and comparison calls
	
	library(data.table)
	out <- "07_analisi_finale/18_controlli_integrativi"
	d <- as.data.table(readRDS(file.path(out, "22_data_with_topographic_controls.rds")))
	reference <- fread("07_analisi_finale/03_metriche/metriche_75_modelli.csv")
	stopifnot(nrow(d) == 12705L, nrow(reference) == 75L)
	stopifnot(sum(d$presenza == 1L) == 2705L, sum(d$presenza == 0L) == 10000L)
	cv <- readRDS("02_dati_elaborati/GBIF/CV_100km_diagnostica.rds")
	stopifnot(cv$n_folds == 5L, nrow(cv$distances) == 5L, nrow(cv$novelty) == 5L)
	k <- fread("06_controlli_qualita/GAM/GAM_k_check_25_modelli.csv")
	k[, Review := is.finite(k_index) & is.finite(p_value) & k_index < 1 & p_value < 0.05]
	stopifnot(nrow(k) == 170L, sum(k$Review) == 11L)
	paired_cbi <- dcast(reference[Scenario %in% c("A_Baseline", "C_3km")],
	                    Algoritmo + Fold ~ Scenario, value.var = "CBI")
	paired_cbi[, Delta_CBI := C_3km - A_Baseline]
	stopifnot(nrow(paired_cbi) == 15L, all(is.finite(paired_cbi$Delta_CBI)))
	print(paired_cbi[, .(Mean_Delta_CBI = mean(Delta_CBI), SD_Delta_CBI = sd(Delta_CBI)), by = Algoritmo])
	# Historical source call omitted: use run.R to launch the distributed archive audit.
