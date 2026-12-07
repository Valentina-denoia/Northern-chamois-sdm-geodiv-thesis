# Verification report

Runs of 26 November 2026. Environment: R 4.5.2, Windows 11, package versions
as in Table B.1 (`outputs/tables/table_B1_package_versions.csv`). Every check
listed here is recorded with its expected value, observed value and tolerance
in `outputs/verification/<stage>_checks.csv`. Status codes: PASS = equal
within tolerance; DIFFERENT = a documented, expected discrepancy (optional
check); FAIL = an unexpected discrepancy (none occurred).

## 1. Summary

| Stage | What was re-executed | Result |
|---|---|---|
| 00 Environment | Grid from the perimeter. BIO12 from the 252 CHELSA monthly precipitation clips. Elevation and slope from the native GLO-90 mosaic, with slope recomputed by `terrain()`. Tree cover from the 42 MOD44B HDF files (21 years). ESA grassland and bare fractions from the 2010–2020 NetCDF files and from the archived annual layers. Baseline stack and modelling domain. | 67 PASS, 1 DIFFERENT. Every layer equals the archived layer. 190,263 complete cells. The DIFFERENT item is the CRS metadata string of the grid (same EPSG:3035 grid; cell pattern identical). |
| 01 Occurrences | Full screening from `occurrence.txt` | 24 PASS. Table 1 counts exact. Same representative record in all 2,705 cells. 1,880 stable cells. Table C.9 exact. 250/1,000-m threshold counts exact. |
| 02 Roughness | Sq at 1/3/5/9 km from the archived block moments. 60 direct least-squares windows. Moments recomputed from the current DEM file. | PASS: archived surfaces reproduced (max. 3.05 × 10⁻⁵ m, single-precision storage). Direct fit = moment algebra (≤ 10⁻⁶ m). DIFFERENT: see §3.1. |
| 03 Sampling | Background sample (seed 42) and `cv_spatial` folds | 11 PASS. Background and folds regenerated **identically**. |
| 04 Dataset | Extraction at 12,705 cells; Spearman ρ; VIF; BIO5/BIO6 | 29 PASS. All predictor values, correlations (0.735, 0.597, 0.585, −0.618), VIFs (3.185, 3.201, 3.302, 3.316; exploratory 9.356, 7.647, 3.351, 2.396) and temperature diagnostics (ρ = −0.958, −0.938; VIF 18.1, 24.5, 13.6). |
| 05 Benchmark | 75 archived models evaluated. 75 models refitted (direct engine; `ranger` for RF). `sdm` cross-check on scenario C. | 8 PASS. AUC and CBI from the archived models equal the archive (≤ 5.6 × 10⁻¹⁶). All 75 refits reproduce the archived held-out predictions exactly (maximum difference 0), and so do the 10 refits made with `sdm` itself. |
| 06 GAM diagnostics | `k.check` and `concurvity` on 25 GAMs; k = 20 refits | 9 PASS. EDF, k-index and randomisation p-values identical to the archive (same seeds). 170 terms, 11 flagged. k = 20 results exact. |
| 07 CV diagnostics | Nearest-presence distances; `cv_summary` MESS; `cv_spatial_autocor` | 7 PASS. Fold medians, the 357 and 820 cells within 5/10 km, MESS percentages (3.4, 1.4, 0.5, 0.4, 0.2) and autocorrelation ranges (29.08–122.39 km, median 69.99 km). |
| 08 Stable presences | 30 models evaluated and refitted | 6 PASS. Refitted predictions identical (maximum difference 0). |
| 09 10-km exclusion | Training removals; 20 models evaluated and refitted | 6 PASS. Removals 973, 710, 831, 659 and 1,040 (mean 842.6). Refits identical. |
| 10 Topographic controls | RAW and SLOPE rasters; 30 models refitted | 13 PASS, 2 DIFFERENT. RAW and SLOPE rasters and their values at the 12,705 cells equal the archive. Descriptor means, medians and ρ (0.712, 0.803, 0.887) match. RAW and SLOPE AUC equal the archive (≤ 5.6 × 10⁻¹⁶). The two DIFFERENT checks compare against the current DEM file (§3.1): the 100-m slope recomputed from it differs from the archived 100-m slope by up to 35.3° (maximum over the grid; the cells were not investigated), and direct RAW windows by up to 0.13 m. The archived 3-km SLOPE layer was built from the archived 1-km block-mean layer, which the 100-m slope reproduces to 2 × 10⁻⁶°. |
| 11 Background replicates | Five samples (seeds 1043–1047) and folds regenerated; 150 models refitted | 19 PASS. Samples and fold assignments identical. AUC equal to the archive. |
| 12 Partitions | 70/120-km partitions; 60 models refitted | 5 PASS. Both partitions regenerated identically. AUC equal to the archive. 40 of 45 comparisons positive. |
| 13 Permutation importance | 2,100 individual + 45 grouped permutations | 5 PASS. Every effect equal to the archive (tolerance 10⁻¹²). Repetitions 1–3 equal the earlier three-repetition file. |
| 14 Marginal responses | Full-data scenario-C models refitted; 400 × 40 profiles | 3 PASS. Curves equal to the archived curves (tolerance 10⁻⁸). |
| 15 Maps | Six full-data maps refitted and projected; C − A; Figure 10 limit; RF fold maps, mean and SD; group summaries | 18 PASS. All six maps equal the archived maps (maximum difference 0). Table 8 statistics, the Figure 10 limit (0.173473; 5,708 of 570,789 values beyond), the RF fold maps and SD, and the group and departure summaries all equal the archive. |
| 16 Figures | Figures 4–11 drawn | 8 PASS (files written). See `docs/figures.md`. |
| 17 Consistency | 253 registered thesis values compared at printed precision | 251 MATCH, 2 MISMATCH. Both mismatches are rounding slips in the thesis text: 20.13 % should be 20.12 %, and 0.00015 should be 0.00014. See `docs/thesis_corrections.md` items 3 and 19. |

## 2. Model refits

| Analysis | Models | Engine | Result |
|---|---|---|---|
| Benchmark | 75 | Direct GLM/GAM, `ranger` RF; `sdm` for 10 GLM/GAM of scenario C | Exact (maximum prediction difference 0) |
| Stable presences | 30 | Direct, `ranger` | Exact |
| 10-km exclusion | 20 | Direct | Exact |
| Topographic controls | 30 | Direct, `ranger` | AUC equal to the archive |
| Background replicates | 150 | Direct, `ranger` | AUC equal to the archive |
| Partitions | 60 | Direct, `ranger` | AUC equal to the archive |
| Full-data maps | 6 | Direct, `ranger` | Maps equal to the archive |

The "direct" engine fits `glm(binomial)` and
`mgcv::gam(binomial, s(x, k = -1, bs = "tp"), GCV.Cp)`, which is the
specification stored in the archived `sdm` models. Through `sdm`, a GAM refit
took several minutes, against about 30 s directly. The same estimator is
used, and stage 05 shows that both engines give identical predictions.

Run times on the test laptop (8 cores, several stages in parallel): stages
00–04 about 5 min; benchmark about 23 min, including the slow `sdm`
cross-check; sensitivity stages 5–30 min each; permutations about 21 min;
maps about 10 min.

## 3. Discrepancies and their explanation

### 3.1 The archived 100-m DEM file is not the file used for Sq

- `DEM_100m_EPSG3035_Alpi_bbox.tif` has the timestamp 22 November 2026 02:05.
  The block moments and the 3/5/9-km Sq rasters have the timestamp
  15 November 2026. The topographic direct checks, which reproduced the RAW
  descriptor to 4 × 10⁻¹¹ m, have the timestamp 22 November 2026 01:52, that
  is, before the DEM was rewritten.
- Sq recomputed from the archived moments reproduces the archived Sq. Direct
  plane fits on the *current* DEM file differ from the archived Sq by up to
  0.17 m in the 60 sampled windows. Moments recomputed from the current file
  give Sq that differs at the 12,705 modelling cells by 0.03–0.08 m on
  average, and by at most 1.42 m (1 km), 0.42 m (3 km), 0.28 m (5 km) and
  0.17 m (9 km). The Spearman ρ with the archived values is ≥ 0.99999
  (`outputs/verification/roughness_current_dem_differences.csv`).
- The 1-km elevation and slope predictors are unaffected: they are rebuilt
  exactly from the native mosaic.
- **Consequence:** the modelling inputs, and therefore all results, are
  unaffected. A full rebuild of Sq from the raw DEM would not reproduce the
  archived Sq exactly unless the 15 November DEM is restored. **Recommendation:**
  restore that DEM from a backup if one exists. Otherwise, document the
  difference (done in the revised Appendix A.2).

### 3.2 Archived full-data models fitted by `sdm`

`glm`/`gam` objects that `sdm` fitted without a test set store placeholder call
arguments (for example `..5`). `predict()` cannot evaluate these outside
`sdm`. The repository therefore predicts GLMs from their coefficients
(`plogis(X·β)`, mathematically identical) and removes the placeholders before
`predict.gam()` (the models have no offsets). `tests/test_appendix_listings.R`
uses this path on the archived full-data models and reproduces the archived
marginal curves to 5 × 10⁻¹⁶.

### 3.3 Code in Appendix A that would not run

The listings called undefined helpers, contained Italian column names and
paths, and Listing A.1 used `extract(..., ID = FALSE)` on a coordinate matrix,
which stops under terra 1.9-50. All of these are corrected in the revised
appendix. The nine revised listings parse. A.1, A.3, A.4, A.6 and A.9 were
executed (`outputs/verification/appendix_listings_test.csv`): A.1 regenerates
the archived design identically and A.6 the archived curves.

## 4. Final status

- 18 stage check files: **0 FAIL**. The DIFFERENT items are: the grid's CRS
  metadata string (one item), and four comparisons against the rewritten
  100-m DEM file (§3.1).
- Revised Appendix A: the nine listings parse, and five were executed with
  results equal to the archive (`appendix_listings_test.csv`). The Word file
  was opened by Microsoft Word through automation and reported 27 pages. The
  export to PDF for visual inspection did not complete in this environment, so
  the layout was not inspected visually.
- Not re-executed: the download and clipping of the global CHELSA files and the
  mosaicking of the GLO-90 tiles (their sources are not archived); ESA layers
  for 2000–2009 (NetCDF not archived); the descriptive QA statistics of
  Tables C.10–C.13 (taken from the archive); the exploratory USE analysis
  (not part of the thesis).
