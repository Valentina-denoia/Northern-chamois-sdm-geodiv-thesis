# Model fitting, prediction and evaluation functions shared by the modelling,
# sensitivity, importance and mapping stages. The settings reproduce the
# archived models exactly (see docs/functions.md for each argument).

# sdm must be attached (not only loaded) because it initialises its method
# registry when attached, as in the original analysis (library(sdm)).
if (requireNamespace("sdm", quietly = TRUE)) suppressPackageStartupMessages(library(sdm))
# Loading mgcv and ranger registers their predict() methods for archived models.
invisible(lapply(c("mgcv", "ranger"), requireNamespace, quietly = TRUE))

# Rank-based AUC (Mann-Whitney statistic); ties receive average ranks.
auc_rank <- function(observed, predicted) {
  observed <- as.integer(observed)
  predicted <- as.numeric(predicted)
  stopifnot(length(observed) == length(predicted), all(observed %in% c(0L, 1L)),
            all(is.finite(predicted)))
  n_presence <- sum(observed == 1L)
  n_background <- sum(observed == 0L)
  stopifnot(n_presence > 0L, n_background > 0L)
  ranks <- rank(predicted, ties.method = "average")
  (sum(ranks[observed == 1L]) - n_presence * (n_presence + 1) / 2) /
    (n_presence * n_background)
}

# Continuous Boyce Index of held-out predictions (ecospat.boyce); NA with a
# message when the index cannot be computed.
boyce_index <- function(observed, predicted) {
  settings <- PARAMS$boyce
  tryCatch({
    result <- ecospat::ecospat.boyce(
      fit = predicted, obs = predicted[observed == 1L], nclass = settings$nclass,
      window.w = settings$window_w, res = settings$res, PEplot = FALSE,
      rm.duplicate = settings$rm_duplicate, method = settings$method)
    value <- as.numeric(result$cor)
    if (length(value) != 1L || !is.finite(value)) {
      list(value = NA_real_, error = "non-finite CBI")
    } else {
      list(value = value, error = "")
    }
  }, error = function(e) list(value = NA_real_, error = conditionMessage(e)))
}

# GLM or GAM. engine = "sdm" calls sdm exactly as in the original analysis
# (sdmData() with an independent test set, set.seed(42), sdm()). engine = "direct"
# fits the same estimator that sdm builds - glm(binomial, linear terms) or
# mgcv::gam(binomial, s(x, k = -1, bs = "tp") for every predictor, GCV.Cp/UBRE) -
# without sdm's bookkeeping; stage 05 verifies that both engines reproduce the
# archived predictions (see docs/functions.md and docs/verification_report.md).
fit_sdm_model <- function(training, predictors, algorithm, testing = NULL,
                          seed = PARAMS$seed, engine = RUN_OPTIONS$model_engine) {
  if (engine == "direct") return(fit_direct_model(training, predictors, algorithm, testing))
  model_formula <- reformulate(predictors, response = "presence")
  columns <- c("presence", predictors)
  training_df <- as.data.frame(training)[, columns]
  sdm_data <- if (is.null(testing)) {
    sdm::sdmData(formula = model_formula, train = training_df)
  } else {
    sdm::sdmData(formula = model_formula, train = training_df,
                 test = as.data.frame(testing)[, columns])
  }
  set.seed(seed)
  sdm::sdm(formula = model_formula, data = sdm_data, methods = tolower(algorithm))
}

# Direct GLM/GAM fit with sdm's model specification; returns an object of class
# "direct_sdm" holding the fitted model and, if a test set is given, its
# held-out predictions (the same information sdm stores as "test.indep").
fit_direct_model <- function(training, predictors, algorithm, testing = NULL) {
  training <- as.data.frame(training)
  fitted <- if (algorithm == "GLM") {
    stats::glm(reformulate(predictors, response = "presence"), family = stats::binomial(), data = training)
  } else {
    smooths <- sprintf("s(%s, k = -1, bs = \"tp\")", predictors)
    mgcv::gam(reformulate(smooths, response = "presence"), family = stats::binomial(),
              method = "GCV.Cp", data = training)
  }
  result <- list(fitted = fitted, observed = NULL, predicted = NULL)
  if (!is.null(testing)) {
    result$observed <- as.integer(testing$presence)
    result$predicted <- as.numeric(stats::predict(fitted, newdata = as.data.frame(testing), type = "response"))
  }
  structure(result, class = "direct_sdm")
}

# Probability Random Forest with the settings of Table 4.
fit_rf_model <- function(training, predictors, seed) {
  settings <- PARAMS$rf
  ranger::ranger(
    x = as.data.frame(training)[, predictors, drop = FALSE],
    y = factor(training$presence, levels = c(0, 1)),
    probability = TRUE, num.trees = settings$num_trees, mtry = settings$mtry,
    min.node.size = settings$min_node_size, splitrule = settings$splitrule,
    importance = "none", seed = as.integer(seed), num.threads = settings$num_threads,
    write.forest = TRUE, verbose = FALSE)
}

fit_model <- function(algorithm, training, predictors, testing = NULL, fold = 0L) {
  if (algorithm == "RF") return(fit_rf_model(training, predictors, PARAMS$seed + fold))
  fit_sdm_model(training, predictors, algorithm, testing)
}

# Underlying glm/gam object stored inside an sdmModels object.
sdm_fitted_object <- function(model) {
  if (inherits(model, "direct_sdm")) return(model$fitted)
  info <- sdm::getModelInfo(model)
  stopifnot(nrow(info) == 1L, isTRUE(info$success[1]))
  sdm::getModelObject(model, id = info$modelID[1])
}

# Observed classes and predictions of the independent test set stored by sdm.
sdm_test_predictions <- function(model) {
  if (inherits(model, "direct_sdm")) return(list(observed = model$observed, predicted = model$predicted))
  info <- sdm::getModelInfo(model)
  stopifnot(nrow(info) == 1L, isTRUE(info$success[1]))
  evaluation <- model@models[[as.character(info$species[1])]][[
    as.character(info$method[1])]][[as.character(info$modelID[1])]]@evaluation[["test.indep"]]
  list(observed = as.integer(evaluation@observed),
       predicted = as.numeric(evaluation@predicted))
}

# Suitability scores for new data. 'model' is a ranger forest (RF) or the
# glm/gam object returned by sdm_fitted_object().
predict_scores <- function(model, algorithm, newdata) {
  newdata <- as.data.frame(newdata)
  if (algorithm == "RF") {
    required <- model$forest$independent.variable.names
    missing <- setdiff(required, names(newdata))
    if (length(missing) > 0L) stop("Missing RF predictors: ", paste(missing, collapse = ", "))
    probabilities <- predict(model, data = newdata[, required, drop = FALSE],
                             num.threads = PARAMS$rf$num_threads)$predictions
    return(as.numeric(probabilities[, "1"]))
  }
  if (inherits(model, "glm") && !inherits(model, "gam")) {
    # Linear predictor from the coefficients: identical to predict(type = "response")
    # and robust to sdm-internal call arguments (for example '..5') stored in the
    # call of glm objects fitted by sdm without a test set.
    terms_rhs <- stats::delete.response(stats::terms(model))
    design <- stats::model.matrix(terms_rhs, stats::model.frame(terms_rhs, newdata))
    return(as.numeric(stats::plogis(design %*% stats::coef(model)[colnames(design)])))
  }
  # GAMs fitted by sdm without a test set store placeholder arguments such as
  # 'offset = ..5' in their call; predict.gam() would try to evaluate them.
  # Placeholders are removed (the models were fitted without offsets).
  if (!is.null(model$call)) {
    arguments <- as.list(model$call)[-1]
    placeholders <- names(arguments)[vapply(arguments, function(a) is.symbol(a) &&
                                              grepl("^\\.\\.[0-9]+$", as.character(a)), logical(1))]
    for (argument in placeholders) model$call[[argument]] <- NULL
  }
  as.numeric(stats::predict(model, newdata = newdata, type = "response"))
}

# Archived fold-wise model files (benchmark of 75 models).
benchmark_model_file <- function(algorithm, scenario, fold) {
  directory <- switch(algorithm, GLM = archive_file("glm_models_dir"),
                      GAM = archive_file("gam_models_dir"), RF = archive_file("rf_models_dir"))
  file.path(directory, sprintf("%s_%s_fold%d.rds", algorithm, scenario, fold))
}

# Load an archived model and return the object used for prediction.
load_prediction_model <- function(path, algorithm) {
  model <- readRDS(path)
  if (algorithm == "RF") model else sdm_fitted_object(model)
}

# Evaluate a fitted model on a test set: AUC, CBI and counts.
evaluate_scores <- function(observed, predicted) {
  boyce <- boyce_index(observed, predicted)
  data.table(auc = auc_rank(observed, predicted), cbi = boyce$value, cbi_error = boyce$error,
             n_test = length(observed), n_presences = sum(observed == 1L),
             n_background = sum(observed == 0L))
}

# Held-out predictions for one algorithm, predictor set and test fold. Archived
# models (if a path is given and exists) are evaluated without refitting; the
# model is refitted when 'refit' is TRUE. 'data' must contain presence, fold
# and the predictors; 'test_fold' is deliberately not called 'fold' to avoid
# data.table scoping of the column of the same name.
fold_predictions <- function(algorithm, data, predictors, test_fold, archived_model = NULL,
                             refit = TRUE) {
  data <- as.data.table(data)
  training <- data[data[["fold"]] != test_fold]
  testing <- data[data[["fold"]] == test_fold]
  scores <- function(model) {
    if (algorithm == "RF") predict_scores(model, "RF", testing[, ..predictors])
    else sdm_test_predictions(model)$predicted
  }
  result <- list(observed = as.integer(testing$presence), archived = NULL, refitted = NULL,
                 n_training = nrow(training))
  if (!is.null(archived_model) && file.exists(archived_model)) {
    result$archived <- scores(readRDS(archived_model))
  }
  if (refit) result$refitted <- scores(fit_model(algorithm, training, predictors, testing, test_fold))
  result
}

# Run a grid of algorithms x scenarios x folds; cache each combination as an
# .rds file in 'cache_dir' so that interrupted runs resume where they stopped.
run_fold_experiment <- function(experiment, data, scenarios, algorithms, cache_dir,
                                archived_model_path = function(algorithm, scenario, fold) NULL,
                                refit = TRUE) {
  dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)
  grid <- CJ(algorithm = algorithms, scenario = names(scenarios), fold = FOLDS, sorted = FALSE)
  rbindlist(lapply(seq_len(nrow(grid)), function(i) {
    algorithm <- grid$algorithm[i]
    scenario <- grid$scenario[i]
    test_fold <- grid$fold[i]
    cache <- file.path(cache_dir, sprintf("%s_%s_%s_fold%d.rds", experiment, algorithm, scenario, test_fold))
    predictions <- cached_rds(cache, function() {
            archived_path <- archived_model_path(algorithm, scenario, test_fold)

      if (!refit && (is.null(archived_path) ||
                     !file.exists(archived_path))) {
        stop("No archived model or cached predictions available for: ",
             basename(cache))
      }
      fold_predictions(algorithm, data, scenarios[[scenario]], test_fold,
                       archived_model_path(algorithm, scenario, test_fold), refit)
    })
    data.table(
      experiment = experiment, algorithm = algorithm, scenario = scenario, fold = test_fold,
      n_training = predictions$n_training, n_test = length(predictions$observed),
      auc_archived_model = if (is.null(predictions$archived)) NA_real_ else
        auc_rank(predictions$observed, predictions$archived),
      auc_refitted = if (is.null(predictions$refitted)) NA_real_ else
        auc_rank(predictions$observed, predictions$refitted),
      max_abs_prediction_difference = if (is.null(predictions$archived) || is.null(predictions$refitted))
        NA_real_ else max(abs(predictions$archived - predictions$refitted)))
  }))
}

# Paired C - A differences from an experiment table (one AUC column).
paired_c_minus_a <- function(results, auc_column, by = c("experiment", "algorithm")) {
  wide <- dcast(results, as.formula(paste(paste(c(by, "fold"), collapse = " + "), "~ scenario")),
                value.var = auc_column)
  wide[, delta_auc := C_3km - A_Baseline]
  wide[]
}

# Paired differences relative to the baseline scenario, by algorithm and fold.
paired_differences <- function(metrics, value = "auc", baseline = "A_Baseline") {
  base <- metrics[scenario == baseline, c("algorithm", "fold", value), with = FALSE]
  setnames(base, value, "baseline_value")
  paired <- merge(metrics[scenario != baseline], base, by = c("algorithm", "fold"))
  paired[, delta := get(value) - baseline_value]
  paired[]
}

summarise_paired <- function(paired, by = c("algorithm", "scenario")) {
  paired[, .(mean_delta = mean(delta), sd_delta = sd(delta), min_delta = min(delta),
             max_delta = max(delta), positive_folds = sum(delta > 0), n_folds = .N),
         by = by]
}
