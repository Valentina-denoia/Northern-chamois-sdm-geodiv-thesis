	
	# Listing A.5 - Individual and grouped predictor permutations
	
	predictors <- scenarios[["C_3km"]]
	individual_results <- list()
	grouped_results <- list()
	
	for (algorithm_i in algorithms) {
	  for (fold_i in 1:5) {
	    archived_model <- readRDS(model_archive_file(algorithm_i, "C_3km", fold_i))
	    fitted_model <- if (algorithm_i == "RF") archived_model else sdm_fit(archived_model)
	    testing <- model_data[model_data$fold == fold_i]
	    predictor_data <- as.data.frame(testing[, ..predictors])
	    observed <- testing$presence
	    reference_auc <- auc_rank(observed, predict_archived(fitted_model, algorithm_i, predictor_data))
	
	    for (predictor_i in predictors) {
	      for (rep_i in 1:3) {
	        set.seed(3000L + fold_i * 100L + match(predictor_i, predictors) * 10L + rep_i)
	        permuted <- predictor_data
	        permuted[[predictor_i]] <- sample(predictor_data[[predictor_i]])
	        permuted_auc <- auc_rank(observed, predict_archived(fitted_model, algorithm_i, permuted))
	          individual_results[[length(individual_results) + 1L]] <- data.table(
	          algorithm = algorithm_i, fold = fold_i, predictor = predictor_i,
	          repetition = rep_i, delta_auc = reference_auc - permuted_auc
	        )
	      }
	    }
	
	    for (rep_i in 1:3) {
	      set.seed(8000L + fold_i * 100L + rep_i)
	      shuffled_rows <- sample.int(nrow(predictor_data))
	      permuted <- predictor_data
	      selected <- c("Slope_deg", "Sq_detrended_3km")
	      permuted[, selected] <- predictor_data[shuffled_rows, selected]
	      grouped_auc <- auc_rank(observed, predict_archived(fitted_model, algorithm_i, permuted))
	        grouped_results[[length(grouped_results) + 1L]] <- data.table(
	        algorithm = algorithm_i, fold = fold_i, repetition = rep_i,
	        delta_auc = reference_auc - grouped_auc
	      )
	    }
	  }
	}
	
	individual_results <- rbindlist(individual_results)
	grouped_results <- rbindlist(grouped_results)
	stopifnot(nrow(individual_results) == 315L, nrow(grouped_results) == 45L)
	
	importance_folds <- individual_results[
	  , .(fold_importance = mean(delta_auc)), by = .(algorithm, predictor, fold)
	]
	importance_summary <- importance_folds[
	  , .(mean_importance = mean(fold_importance), sd_between_folds = sd(fold_importance)),
	  by = .(algorithm, predictor)
	]
	grouped_folds <- grouped_results[, .(fold_importance = mean(delta_auc)), by = .(algorithm, fold)]
	grouped_summary <- grouped_folds[
	  , .(mean_importance = mean(fold_importance), sd_between_folds = sd(fold_importance)),
	  by = algorithm
	]
	print(importance_summary, digits = 6)
	print(grouped_summary, digits = 6)
