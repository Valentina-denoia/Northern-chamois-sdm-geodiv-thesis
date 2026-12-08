# Computational verification and reproducibility

## 1. Scope of verification

The repository accompanies the MSc thesis by Valentina De Noia and provides a structured reconstruction of the analytical workflow, together with archived modelling inputs, held-out predictions, analytical tables and geographical prediction surfaces.

The verification framework distinguishes between numerical checks against archived results, recalculation from stored predictions, reuse of intermediate analytical products and independent recomputation from source data.

Agreement with archived results establishes numerical consistency at the assessed checkpoints. It does not, by itself, demonstrate complete reconstruction from the native environmental products.

## 2. Historical stage-level verification

The archive-based verification conducted on 26 November 2026 completed all 18 analytical stages without blocking failures.

The following counts describe the historical verification files preserved in the repository snapshot examined on 7 December 2026.

| Stage | PASS | DIFFERENT |
|---|---:|---:|
| 00 Environmental predictors | 21 | 1 |
| 01 Occurrence screening | 24 | 0 |
| 02 Multiscale roughness | 13 | 1 |
| 03 Sampling and spatial folds | 11 | 0 |
| 04 Modelling dataset and collinearity | 29 | 0 |
| 05 Benchmark models | 4 | 0 |
| 06 GAM diagnostics | 9 | 0 |
| 07 Cross-validation diagnostics | 7 | 0 |
| 08 Stable presences | 5 | 0 |
| 09 Geographical exclusion buffer | 5 | 0 |
| 10 Topographic controls | 13 | 2 |
| 11 Background replicates | 19 | 0 |
| 12 Alternative spatial partitions | 5 | 0 |
| 13 Permutation importance | 5 | 0 |
| 14 Marginal responses | 3 | 0 |
| 15 Geographical predictions | 18 | 0 |
| 16 Figures | 8 | 0 |
| 17 Thesis consistency | 1 | 0 |
| Total | 200 | 4 |

These counts represent the historical snapshot rather than a new execution of the complete workflow.

The current stage-level records are available in `outputs/verification/`.


## 3. Comparison with the original project archive

The subsequent repository audit compared distributed analytical outputs with the original project archive.

The following results were established:

- All 75 benchmark AUC values were independently recalculated from stored held-out prediction vectors and agreed with the archived metrics to numerical precision.
- All 290 supplementary AUC evaluations agreed with their corresponding archived results.
- The 2,100 individual permutation evaluations and 45 grouped permutation evaluations agreed with the original result tables.
- All 120 marginal response estimates agreed with the archived numerical results.
- The 16 geographical prediction and variability rasters were identical to their archived counterparts at file-checksum level.
- Cell identifiers, coordinates, presence-background labels, spatial fold assignments and all ten environmental predictors agreed between the original and distributed modelling datasets.
- All 25 distributed GeoTIFF files used a coordinate reference system semantically equivalent to EPSG:3035 and a modelling resolution of 1 km.
- All 48 R scripts passed the syntax check conducted during the repository revision.

These comparisons did not involve additional model fitting.

## 4. Consistency with registered thesis values

The historical numerical register initially returned 251 matches, two mismatches and no missing values among 253 entries.

The mismatches concerned the percentage of fold-1 test presences within 10 km of a training presence and the mean absolute prediction change under the expanded GAM specification.

The registered values were subsequently reconciled with the revised thesis:

- Fold-1 geographical distance diagnostic: 20.12%.
- Mean absolute GAM prediction change: 0.00014.

The consistency stage executed on 8 December 2026 returned:

| Status | Number |
|---|---:|
| MATCH | 253 |
| MISMATCH | 0 |
| MISSING | 0 |

The complete value-level comparison is available in `outputs/verification/thesis_consistency.csv`.

The register covers the numerical quantities explicitly listed in `config/thesis_reported_values.csv`.

## 5. Documented technical discrepancies

Four comparisons in the historical stage-level verification were marked DIFFERENT.

| Comparison | Historical result |
|---|---|
| Generated and archived grid CRS definitions | FALSE |
| Direct detrended Sq from the current DEM | Maximum difference: 0.166255595 m |
| Fine-resolution slope from the current DEM | Maximum difference: 35.30684662 degrees |
| Direct RAW from the current DEM | Maximum difference: 0.1326478422 m |

### Coordinate reference system

The historical CRS comparison returned FALSE despite agreement in grid geometry and cell membership.

Subsequent semantic CRS comparisons confirmed that the 25 distributed GeoTIFF files used EPSG:3035.

The original stage-level record is retained for transparency. 

### Historical and current elevation surfaces

The verification records indicate that the archived 100-m DEM was rewritten on 22 November 2026, following the original  roughness calculations of 15 November 2026.

Direct calculations from the available DEM do not reproduce the original roughness surfaces exactly.

The archived elevation moments and modelling predictors are therefore retained. Recovery of the historical DEM would be required for exact reconstruction of the original topographic calculations from the elevation surface.

The maximum slope discrepancy concerns the 100-m slope surface, rather than the aggregated 3-km neighbourhood mean-slope predictor.

## 6. Environmental data quality

The original environmental quality diagnostics supporting Tables C.10-C.13 are preserved in `outputs/data_quality/`.

The distributed diagnostic files were recovered from the original project archive. Their provenance and checksums are recorded in `outputs/data_quality/provenance.csv`.

The audits address environmental domain completeness, raster-to-dataset consistency, land-cover precision, annual reconstruction of land-cover fractions and MOD44B and ESA source-quality indicators.

## 7. Appendix A and computational environment

All nine revised Appendix A listings passed syntax checks.

Selected listings were evaluated against archived outputs. Listing A.3 was tested at the function-definition level, without executing the model-refitting procedure.

Detailed listing-specific results are available in `outputs/verification/appendix_listings_test.csv`.

Table B.1 documents the software environment of the November 2026 audit. Subsequent verification environments should be recorded separately from this historical record.

## 8. Reproducibility and source availability

The distributed analytical outputs can be inspected without refitting the models.

Execution of the reconstructed workflow requires the relevant source files and archived intermediate products listed in `config/archive_index.csv`.

Complete reconstruction from native environmental products remains conditional on source availability and provenance.

The original global CHELSA files and individual GLO-90 tiles are not retained in the examined archive. The ESA NetCDF files for 2000-2009 are unavailable, although the corresponding annual processed layers are retained.

The repository therefore documents the numerical consistency of the original analyses without claiming independent end-to-end reproduction of every analytical operation.
