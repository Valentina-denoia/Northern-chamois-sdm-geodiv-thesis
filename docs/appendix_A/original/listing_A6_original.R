	
	# Listing A.6 – Marginal model responses to 3-km roughness
	
	set.seed(42L)
	predictors <- scenarios[["C_3km"]]
	sampled_predictors <- as.data.frame(
	  model_data[sample.int(nrow(model_data), 400L), ..predictors]
	)
	roughness_values <- seq(
	    as.numeric(quantile(model_data$Sq_detrended_3km, 0.05)),
	    as.numeric(quantile(model_data$Sq_detrended_3km, 0.95)), length.out = 40L
	)
	
	response_curves <- rbindlist(lapply(algorithms, function(algorithm_i) {
	  archived_model <- readRDS(full_model_archive_file(algorithm_i, "C_3km"))
	  fitted_model <- if (algorithm_i == "RF") archived_model else sdm_fit(archived_model)
	  mean_scores <- vapply(roughness_values, function(roughness_m) {
	    modified <- sampled_predictors
	    modified$Sq_detrended_3km <- roughness_m
	    mean(predict_archived(fitted_model, algorithm_i, modified))
	  }, numeric(1))
	  data.table(algorithm = algorithm_i, roughness_m = roughness_values,
	             mean_model_score = mean_scores)
	}))
	stopifnot(nrow(response_curves) == 120L)
