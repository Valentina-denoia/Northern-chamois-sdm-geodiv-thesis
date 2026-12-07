# Final consistency and reproducibility assessment

Assessment of 26 November 2026. All evidence is in `outputs/verification/`.

## 1. Reproducibility

| Level | Status | Evidence |
|---|---|---|
| Results from archived models (no refitting) | **Reproduced exactly** | 75 benchmark AUC/CBI values (≤ 5.6 × 10⁻¹⁶); 50 sensitivity models; 2,145 permutations; marginal curves; maps |
| Model refits from the modelling dataset | **Reproduced exactly** | 75 benchmark refits with maximum prediction difference 0 (10 of them also through `sdm` itself); 290 sensitivity refits with AUC equal to the archive; 6 full-data maps equal to the archive |
| Sampling design | **Reproduced exactly** | Background (seed 42), 100-km folds, 70- and 120-km folds, and the five background replicates all regenerated identically with blockCV 4.0-1 and sf 1.1-3 |
| Occurrence processing from the raw GBIF download | **Reproduced exactly** | 379,264 → 25,006 → 24,254 → 24,251 → 2,705 cells (1,880 stable); same representative record per cell; Table C.9 |
| Environmental predictors from the archived sources | **Reproduced exactly** | BIO12 from 252 monthly clips; elevation and slope from the native mosaic; tree cover from the 42 MOD44B HDF files; ESA 2010–2020 from NetCDF; 190,263-cell domain |
| Roughness | **Reproduced from the archived moments; not from the current DEM file** | Sq from moments within 3.1 × 10⁻⁵ m. The 100-m DEM file was rewritten after Sq was derived, so Sq rebuilt from it differs by 0.03–0.08 m on average (ρ ≥ 0.99999) |
| Steps whose sources are not archived | Not reproducible from the archive | CHELSA global files and clipping, GLO-90 tile mosaicking, ESA 2000–2009 |

**Overall:** every analytical result reported in the thesis can be reproduced
from the archive with the repository code. Steps 00 onwards also reproduce
the inputs, with the two exceptions noted above (the rewritten DEM file and
the non-archived global sources).

## 2. Consistency between thesis, code and results

- **Numbers:** 251 of 253 registered thesis values match the regenerated
  outputs at printed precision. The two exceptions are last-digit rounding
  slips (corrections 3 and 19).
- **Methods descriptions:** the screening rule (COUNTRY_COORDINATE_MISMATCH),
  the seeds, the CV settings, the model settings and the permutation design
  all agree with the code that reproduces the archive. One description is
  inaccurate: the number of k-check randomisations (correction 2).
- **Figures:** Figure 10 in the thesis file uses a ±0.6 difference scale,
  while its caption states ±0.173 (correction 1). The other computational
  figures are consistent with their source data.
- **Appendix A:** the original listings were not executable and contained
  Italian identifiers. The revised Appendix A fixes both, and its listings
  parse and run.
- **Repository description:** the thesis text (Section 2 and Appendix B.3)
  describes the earlier transcription-based repository and contains a "(URL)"
  placeholder (corrections 7 and 8).
- **References:** three in-text citations have no entry in the reference list
  (corrections 4 and 5).

## 3. Open points for the author

1. Replace the Figure 10 image (correction 1) and apply corrections 2–5, 7, 8
   and 19 before submission.
2. Choose a licence, and decide whether to deposit the processed modelling
   dataset with the code (see `docs/data_sources.md`).
3. If a backup of the 15 November 2026 100-m DEM exists, restore it to the
   archive. Otherwise keep the clarification in Appendix A.2.
4. Phase 2 comparison with the reference theses remains open: the PDFs could
   not be read in this environment (`docs/reference_standard.md`).
5. Open the revised Appendix A in Word and check its layout. Word opened the
   file without errors (27 pages), but the layout was not inspected visually.
6. Publish the repository: create or update the GitHub repository and replace
   "(URL)" in Appendix B.3.

## 4. Suggested supplementary material

`benchmark_metrics_75.csv` (fold-wise AUC/CBI),
`collinearity_vif_training_folds.csv` (fold VIF, mentioned in Section 2.5 but
not reported), `uncertainty_threshold_sensitivity.csv`, the RF between-fold
group summaries, and `outputs/verification/thesis_consistency.md` as a
reproducibility statement.
