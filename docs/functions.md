# Functions and arguments

This page explains every function defined in `R/functions/`, and the arguments of the package functions whose settings determine the results. The R files contain short comments only. The details are here.

## `R/functions/setup.R`: paths, archive access and verification

| Function | Purpose | Arguments and behaviour |
|---|---|---|
| `find_repository_root()` | Finds the repository folder, so that scripts work from the root or from `R/`. | Looks for `config/parameters.R` in `CHAMOIS_REPO_DIR`, the working directory and two parent folders. |
| `archive_file(key, must_exist = TRUE)` | Returns the absolute path of an archived input. | `key` is a row of `config/archive_index.csv`. The original project keeps its original folder names, and these appear only in that CSV. The function stops if the file is missing. |
| `translate_columns(x)` | Renames archived column names to English using `config/column_dictionary.csv`. | Works in place on a `data.table`. Columns not in the dictionary keep their names. |
| `read_archive_table(key, ...)`, `read_archive_rds(key)`, `read_archive_file_table(path, ...)` | Read an archived CSV or RDS file and translate its column names. | `...` is passed to `data.table::fread()`, for example `colClasses`. |
| `output_file(...)` | Builds a path inside `outputs/` and creates the parent folders. | Same arguments as `file.path()`. |
| `cached_rds(path, compute)` | Supports resumable analytical execution and reuse of stored outputs. | Returns the stored object when the specified file exists. If the file is absent, recomputation requires explicit authorisation. Reused cached objects do not constitute evidence of a newly executed analysis. |
| `start_stage(stage_id, title)` | Initialises an analytical stage and its verification records. | Resets the list of checks and initialises the random-number generator using the configured seed. Analytical stages other than thesis consistency verification require explicit authorisation when the execution safeguard is enabled. |
| `verify(item, expected, observed, tolerance = 0, required = TRUE, source = "", note = "")` | Records one check. | Numeric values pass when `max(abs(expected - observed)) <= tolerance`. Other values must be identical. A failing required check is recorded as `FAIL`. A failing optional check is recorded as `DIFFERENT` (a documented, expected discrepancy). |
| `finish_stage(stop_on_failure = TRUE)` | Writes `outputs/verification/<stage>_checks.csv`. | Stops the run if any required check failed. |

### Reuse of analytical outputs

Existing cached objects should be retained when inspecting the original analytical results. Independent recomputation should be conducted in a separate working copy with fresh output directories and a documented software environment.

The current cache mechanism identifies stored objects by their file paths. It does not establish that the input data and analytical settings associated with an existing object are identical to those of a subsequent execution.


## `R/functions/models.R`: fitting, prediction and evaluation

| Function | Purpose | Arguments and behaviour |
|---|---|---|
| `auc_rank(observed, predicted)` | Area under the ROC curve from ranks (Mann–Whitney statistic). | Ties take average ranks. This gives the same value as the trapezoidal ROC AUC. |
| `boyce_index(observed, predicted)` | Continuous Boyce Index of held-out predictions. | Calls `ecospat::ecospat.boyce(fit = all test predictions, obs = predictions at test presences, nclass = 0, window.w = "default", res = 100, rm.duplicate = TRUE, method = "spearman")`. With `nclass = 0` a moving window is used. `res = 100` evaluates 100 window positions. `rm.duplicate = TRUE` removes repeated predicted-to-expected ratios before the Spearman correlation. Returns `NA` with a message if the index cannot be computed. |
| `fit_sdm_model(training, predictors, algorithm, testing = NULL, seed = 42)` | GLM or GAM through `sdm`. | `sdm::sdmData(formula, train, test)` followed by `set.seed(42)` and `sdm::sdm(formula, data, methods = "glm"/"gam")`. These are the package defaults: a binomial GLM with logit link and linear terms, and an mgcv GAM with one thin-plate smooth per predictor (default basis dimension k = 10) fitted by GCV/UBRE. When `testing` is given, sdm stores the independent-test predictions. Full-data models are fitted without a test set. |
| `fit_rf_model(training, predictors, seed)` | Probability Random Forest. | `ranger::ranger(probability = TRUE, num.trees = 500, mtry = 2, min.node.size = 10, splitrule = "gini", seed = 42 + fold, num.threads = 2)`. The full-data model uses seed 42. |
| `fit_model(algorithm, training, predictors, testing = NULL, fold = 0)` | Dispatches to the two functions above. | RF seed is `42 + fold`. |
| `sdm_fitted_object(model)` | Extracts the `glm`/`gam` object stored in an `sdmModels` object. | Used for prediction on new data. |
| `sdm_test_predictions(model)` | Returns the observed classes and predictions of the independent test set stored by `sdm`. | Used for held-out evaluation of GLM/GAM, exactly as in the original analysis. |
| `predict_scores(model, algorithm, newdata)` | Suitability scores for new data. | RF: probability of class `"1"` from `predict.ranger`. GLM/GAM: `predict(..., type = "response")`. |
| `benchmark_model_file(algorithm, scenario, fold)`, `load_prediction_model(path, algorithm)` | Locate and load archived models. | — |
| `evaluate_scores(observed, predicted)` | AUC, CBI and test-set counts. | — |
| `paired_differences(metrics, value, baseline)`, `summarise_paired(paired)` | Fold-wise differences from scenario A, and their mean, SD, range and number of positive folds. | Differences are paired by algorithm and fold. |
| `fold_predictions(algorithm, data, predictors, test_fold, archived_model, refit)` | Held-out predictions for one fold. | Evaluates the archived model if one exists, and refits when `refit = TRUE`. The argument is called `test_fold` because, inside `data.table` brackets, `fold` would refer to the column. |
| `run_fold_experiment(experiment, data, scenarios, algorithms, cache_dir, archived_model_path, refit)` | Runs a grid of algorithms × scenarios × folds, with one cached file per model. | Returns the AUC of the archived model and of the refit, and the largest prediction difference between them. |
| `paired_c_minus_a(results, auc_column, by)` | Wide table of fold-wise AUC with `delta_auc = C_3km - A_Baseline`. | — |

## `R/functions/roughness.R`: detrended roughness

| Function | Purpose | Details |
|---|---|---|
| `sq_detrended(elevation_window)` | Direct Sq of one square window. | Fits z = b0 + b1·row + b2·column by least squares (`lm.fit`) and returns the sample standard deviation of the residuals. This is the root-mean-square roughness after plane removal, as defined for gradient surface metrics in `geodiv` (Smith et al., 2021). |
| `sq_undetrended(elevation_window)` | Standard deviation of elevations without plane removal (the RAW control). | — |
| `sq_1km_block(elevations)` | `terra::aggregate()` block function for the 1-km layer. | Returns `NA` unless all 100 cells are finite. |
| `block_moments(elevations)` | The four moments of a 10 × 10 block. | Σz, Σz², Σz·r and Σz·c, with row and column positions r, c ∈ {−4.5, …, 4.5} centred on the block. |
| `sq_from_moments(moment_stack, scale_km)` | Sq for windows of `scale_km` × `scale_km` blocks. | Window sums of the moments are obtained with `terra::focal(fun = "sum")`. Block positions are shifted to the window centre by offsets of 10 cells per block. The residual sum of squares of the plane fit is S_zz − S_z²/N − S_rz²/S_rr − S_cz²/S_cc, with S_rr = S_cc = N(N − 1)/12 for a complete square of N = s² cells (because Σr² = s·s(s² − 1)/12). Dividing by N − 1 and taking the square root gives the same value as `sq_detrended()`. Windows with any missing cell are `NA`. |
| `sq_from_window_moments(elevation_window)` | The same algebra applied in memory to one window. | Used to show that the moment algebra and the direct fit agree on identical elevations (agreement within 10⁻⁶ m). |
| `fast_block_moments(dem, filename)` | All block moments of a DEM, using compiled aggregation. | Multiplies the DEM by within-block row and column positions (`terra::init`) and aggregates with `fun = "sum"`. The result equals `aggregate(dem, 10, block_moments)`. |
| `dem_window(dem_100m, x, y, scale_km)` | Elevation matrix of the window centred on a 1-km cell. | `terra::crop(..., snap = "near")`. |

## Package functions whose arguments determine the results

| Call | Settings | Where |
|---|---|---|
| `blockCV::cv_spatial()` | `k = 5`, `size = 100000` (70,000 and 120,000 in stage 12), `hexagon = TRUE`, `selection = "random"`, `iteration = 100`, `balance = TRUE`, `presence_bg = TRUE`, `seed = 42`. The blocks are 100-km hexagons. They are assigned at random to folds, and the best of 100 iterations balances the number of presences and background points per fold. | Stages 03, 12 |
| `blockCV::cv_spatial(selection = "predefined")` | Reassigns new background samples to the archived hexagons (`user_blocks`, `folds_column = "folds"`). | Stage 11 |
| `blockCV::cv_summary(method = "MESS", num_sample = 2000, seed = 42)` | Fold composition, distances and environmental novelty (multivariate environmental similarity surface) of test presences. | Stage 07 |
| `blockCV::cv_spatial_autocor(num_sample = 2000)` | Variogram ranges of the ten predictor layers, used to choose the block size. | Stage 07 |
| `mgcv::k.check(subsample = 5000, n.rep = 200)` | Basis-dimension check. A low k-index (< 1) together with a small randomisation p-value suggests that k is too small. With 200 randomisations the smallest possible non-zero p-value is 0.005. | Stage 06 |
| `mgcv::concurvity(full = TRUE)` | Concurvity of each smooth with all other terms ("worst", "observed", "estimate"). | Stage 06 |
| `terra::project(method = "mean")`, `project(method = "average")` | Area-weighted aggregation of finer rasters to the 1-km grid. | Stage 00 |
| `terra::terrain(v = "slope", unit = "degrees", neighbors = 8)` | Slope from the eight-neighbour (Horn) gradient. | Stages 00, 10 |
