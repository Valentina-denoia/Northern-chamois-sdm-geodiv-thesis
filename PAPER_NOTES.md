# Scientific notes for manuscript review

**Scope:** a concise companion to the R scripts. This is not a finished manuscript, a substitute for the full thesis Methods, or a claim of independent numerical reproduction. References, source DOIs, R package versions and final figure numbering must be reconciled before submission.

## 1. Study design and data

The study considers northern chamois (*Rupicapra rupicapra*) occurrence records from GBIF during 2000–2020 within the Alpine Convention Perimeter 2025. The final 1-km EPSG:3035 modelling grid contains 190,263 complete-predictor cells. Quality filtering retained 25,006 GBIF records, 24,254 after checking membership in the environmental domain, and 24,251 after excluding the `COUNTRY_COORDINATE_MISMATCH` flag. Other issue flags were not excluded automatically. Selecting a representative observation per occupied 1-km cell yielded 2,705 presence cells, including 1,880 geometrically stable assignments. A uniform, non-overlapping background sample comprised 10,000 cells.

Geometric stability means that the positional uncertainty radius is no larger than the occurrence's distance to the nearest edge of its assigned cell; the maximum accepted 500-m uncertainty is a separate data-quality threshold. The 1-km modelling domain is based on complete environmental predictors, not the presence of elevation alone.

## 2. Environmental predictors and roughness

The baseline includes elevation, slope, annual precipitation (BIO12), tree cover, grassland cover and bare/sparse land cover. Detrended root mean square roughness S_q uses a 100-m DEM and square 1-, 3-, 5- and 9-km windows (10×10, 30×30, 50×50 and 90×90 elevation pixels). Each local planar trend is removed before calculating the sample standard deviation of residual elevations. The 1-km measure uses elevation blocks; larger scales combine four precomputed block-level elevation moments with focal operations. For complete square windows, the centred coordinate sum of squares is N(N−1)/12 for N regularly spaced pixels. A historical numerical check evaluated 15 cells at each of four scales (60 comparisons), reporting an approximately 1.47×10⁻⁵-m maximum absolute discrepancy. This historical finding must be distinguished from a newly run verification.

## 3. Models and validation

Scenarios A–E contain the six baseline predictors alone or supplemented by S_q at a single scale (1, 3, 5 or 9 km). GLM and GAM use `sdm`; probability Random Forest uses `ranger` (500 trees, `mtry=2`, minimum terminal node size 10). Five geographically structured folds were generated with 100-km hexagonal `blockCV` blocks and seed 42; archived assignments were reused for all 75 algorithm–scenario–fold evaluations. A 100-km block width does not guarantee 100-km minimum train/test separation.

Held-out AUC is the primary comparative measure, and paired C−A differences are calculated on common folds. Presence–background AUC is interpreted as *relative discrimination against sampled background*. CBI is complementary; counts of finite comparisons and paired CBI differences must be handled explicitly. Selection of the best roughness scale from the evaluated folds is exploratory, rather than independent confirmatory testing.

## 4. Archived numerical results

| Algorithm | Baseline mean AUC | 3-km mean AUC | Archived paired increase |
|---|---:|---:|---:|
| GLM | 0.7127750 | 0.7235449 | +0.0107699 |
| GAM | 0.7301819 | 0.7388084 | +0.0086265 |
| RF | 0.7108373 | 0.7230777 | approximately +0.0122405 |

All five archived folds show a positive C−A AUC difference for each algorithm. The displayed RF means yield +0.0122404 due to rounding; the underlying fold-level results should be consulted before reporting additional precision. The source values are historical, not outputs from the current R execution.

## 5. Predictor importance, sensitivity and maps

The scenario-C importance analysis comprises 315 individual permutation evaluations (seven covariates × three repeats × five folds × three algorithms). Grouped slope–S_q permutation uses the original `8000 + 100 × fold + repetition` seed and produces 45 evaluations; predictors are rearranged jointly to preserve within-pair associations. Grouped scores are not sums of individual scores. Full-data marginal curves include 40 roughness values and a 400-row environmental sample per algorithm (120 results); interventions can create unrealistic predictor combinations. The stable-presence experiment contains 30 evaluations, while a separate 10-km training-data exclusion experiment contains 20 evaluations and includes only GLM and GAM. Full-data maps compare A with C on common valid cells; five RF fold maps provide mean and standard-deviation surfaces. These scores are not independently calibrated occupancy probabilities, and between-fold RF SD is not comprehensive uncertainty.

## 6. Issues for scientific review

1. Confirm the GBIF download DOI and original environmental product citations, along with exact R and package versions.
2. Decide whether the paper should primarily emphasise marginal predictive information from S_q, scale dependence, or both.
3. Consider independent geographic validation before interpreting the 3-km scale as a general ecological optimum.
4. Confirm the final treatment of predictor collinearity, GBIF sampling bias and background-selection sensitivity.
5. Check all published values against the original 75-row metrics table and the original prediction files.
6. Agree on code contributors, software licensing, publication venue and data-release permissions.

## 7. Computational provenance

`01_setup.R` maps the original research archive, loads the 12,705-row analytical data and provides shared model definitions. `02_audit.R` checks historical outputs without refitting and writes a stage-level report and 75-model quality gate. `03_replay.R` contains optional functions for source-record reconstruction, roughness verification, benchmark model refits, individual and grouped permutations, marginal curves, sensitivity analyses and maps. `run.R` is the only user-facing entry point. The code has not been executed end-to-end in the original R environment, and output verification should precede public release or claims of full reproducibility.
