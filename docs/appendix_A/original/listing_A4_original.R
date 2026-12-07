	
	# Listing A.4 - Paired AUC and Continuous Boyce Index
	
	metrics <- fread(archive[["metrics"]])
	setnames(metrics, c("Algoritmo", "Scenario", "Fold", "AUC"),
	         c("algorithm", "scenario", "fold", "auc"))
	if ("CBI" %in% names(metrics)) setnames(metrics, "CBI", "cbi")
	stopifnot(nrow(metrics) == 75L,
	          uniqueN(metrics, by = c("algorithm", "scenario", "fold")) == 75L)
	
	baseline_auc <- metrics[scenario == "A_Baseline",
	                        .(algorithm, fold, auc_baseline = auc)]
	paired_auc <- merge(metrics[scenario != "A_Baseline"], baseline_auc,
	                    by = c("algorithm", "fold"))
	paired_auc[, delta_auc := auc - auc_baseline]
	stopifnot(nrow(paired_auc) == 60L)
	
	auc_summary <- paired_auc[
	  , .(mean_delta_auc = mean(delta_auc), sd_delta_auc = sd(delta_auc),
	      positive_folds = sum(delta_auc > 0), n_folds = .N),
	  by = .(algorithm, scenario)
	]
	print(auc_summary, digits = 7)
	
	if ("cbi" %in% names(metrics)) {
	  cbi_counts <- metrics[, .(n_finite = sum(is.finite(cbi))), by = .(algorithm, scenario)]
	  baseline_cbi <- metrics[scenario == "A_Baseline",
	                          .(algorithm, fold, cbi_baseline = cbi)]
	  paired_cbi <- merge(metrics[scenario != "A_Baseline"], baseline_cbi,
	                      by = c("algorithm", "fold"))
	  paired_cbi[, valid_pair := is.finite(cbi) & is.finite(cbi_baseline)]
	  paired_cbi[, delta_cbi := fifelse(valid_pair, cbi - cbi_baseline, NA_real_)]
	  cbi_summary <- paired_cbi[
	    , .(n_finite_pairs = sum(valid_pair),
	        mean_delta_cbi = if (any(valid_pair)) mean(delta_cbi[valid_pair]) else NA_real_),
	    by = .(algorithm, scenario)
	  ]
	  print(cbi_counts)
	  print(cbi_summary, digits = 6)
	}
