	# Listing A.3 - Model fitting and spatial evaluation
	library(sdm)
	library(ranger)
	library(ecospat)
	# Historical fit_sdm(), fit_rf() and evaluation helpers require the original project; R/refit.R is the supplied optional refit module.
	
	baseline_predictors <- c("Elevation_m", "Slope_deg", "BIO12_mm",
	                           "TreeCover_pct", "Grassland_pct", "BareSparse_pct")
	scenarios <- list(
	  A_Baseline = baseline_predictors,
	  B_1km = c(baseline_predictors, "Sq_detrended_1km"),
	  C_3km = c(baseline_predictors, "Sq_detrended_3km"),
	  D_5km = c(baseline_predictors, "Sq_detrended_5km"),
	  E_9km = c(baseline_predictors, "Sq_detrended_9km")
	)
	
	# Refit only when independent reconstruction is required
	run_model_refit <- FALSE
	if (run_model_refit) {
	  combinations <- CJ(algorithm = algorithms, scenario = names(scenarios), fold = 1:5)
	  model_dir <- out("reconstructed_models")
	  dir.create(model_dir, recursive = TRUE, showWarnings = FALSE)
	  evaluation_results <- vector("list", nrow(combinations))
	
	  for (i in seq_len(nrow(combinations))) {
	    algorithm_i <- combinations$algorithm[i]
	      scenario_i <- combinations$scenario[i]
	      fold_i <- combinations$fold[i]
	    predictors <- scenarios[[scenario_i]]
	    training <- model_data[model_data$fold != fold_i]
	    testing <- model_data[model_data$fold == fold_i]
	    model_path <- file.path(model_dir, sprintf("%s_%s_fold%d.rds", algorithm_i, scenario_i, fold_i))
	
	    if (file.exists(model_path)) {
	      fitted_model <- readRDS(model_path)
	    } else {
	      fitted_model <- if (algorithm_i == "RF") {
	        fit_rf(training, predictors, seed = 42L + fold_i)
	      } else {
	        fit_sdm(training, testing, predictors, algorithm_i)
	      }
	      saveRDS(fitted_model, model_path)
	    }
	
	    evaluation <- if (algorithm_i == "RF") {
	      list(observed = testing$presence,
	           predicted = predict_archived(fitted_model, "RF", testing[, ..predictors]))
	    } else {
	      sdm_test_predictions(fitted_model)
	    }
	
	    evaluation_results[[i]] <- data.table(
	      algorithm = algorithm_i, scenario = scenario_i, fold = fold_i,
	        auc = auc_rank(evaluation$observed, evaluation$predicted),
	      cbi = boyce_index(evaluation$observed, evaluation$predicted)
	    )
	  }
	
	  evaluation_results <- rbindlist(evaluation_results)
	  stopifnot(nrow(evaluation_results) == 75L)
	  fwrite(evaluation_results, file.path(model_dir, "reconstructed_model_evaluations.csv"))
	}
