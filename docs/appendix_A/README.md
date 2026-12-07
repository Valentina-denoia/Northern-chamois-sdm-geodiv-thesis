# Revised Appendix A

| File | Content |
|---|---|
| `Appendix_A_revised_highlighted.docx` | Editable copy of Appendix A with every change visible. Yellow highlight: added or modified text. Yellow highlight with strikethrough: deleted text. In listings, a modified line appears as the struck original line followed by the highlighted new line. |
| `Appendix_A_revised_clean.docx` | The same revision with the changes applied and no highlighting. |
| `listing_changes.csv` | Unchanged, added and deleted lines per listing. |
| `revised/listing_A1.R` … `listing_A9.R` | The revised listings as R files. All of them parse, and A.1, A.3, A.4, A.6 and A.9 are executed by `tests/test_appendix_listings.R`. |
| `original/` | The original listings and the block inventory extracted from the thesis file. |
| `appendix_A_text_edits.R` | Every edit to the prose and captions, with the exact old and new text. |
| `extract_original_appendix_A.R`, `build_appendix_A_docx.R` | Scripts that extract the original and build the Word files from the thesis file. |

Both Word files keep the thesis styles, fonts and page set-up, because they are
built by editing the original WordprocessingML. Empty spacer paragraphs were
removed to make the layout more compact. The text is in English only.

## Evidence for the statements added to Appendix A

| Statement | Evidence |
|---|---|
| MOD44B masking rule reproduces the 21 annual layers | `outputs/verification/00_environment_checks.csv` (run with `rebuild_modis_from_hdf = TRUE`) |
| Background sample and folds regenerated identically | `outputs/verification/03_sampling_checks.csv` |
| Sq from the archived moments matches the archived surfaces (≤ 3.1 × 10⁻⁵ m); direct fits agree with the moment algebra (≤ 10⁻⁶ m); the current DEM file differs | `outputs/verification/02_roughness_checks.csv`, `roughness_direct_checks.csv`, `roughness_current_dem_differences.csv`; file timestamps in `docs/verification_report.md` |
| Refitted models reproduce the archived predictions | `outputs/verification/05_benchmark_checks.csv` |
| Figure 8 uses 20 repetitions; repetitions 1–3 equal the earlier run | `outputs/verification/13_permutation_importance_checks.csv` |

## Rebuilding

From the repository root:

```
Rscript docs/appendix_A/extract_original_appendix_A.R "<path to thesis .docx>"
Rscript docs/appendix_A/build_appendix_A_docx.R "<path to thesis .docx>"
```

Checks performed: the XML parses; the nine listings are present; the counts
of highlighted and struck runs match the edits (155 and 69); and Microsoft
Word, driven by automation, opened the highlighted file without errors
(27 pages). The PDF export used for visual inspection did not complete in this
environment, so the layout was not inspected visually. Open the file in Word
to confirm its appearance.
