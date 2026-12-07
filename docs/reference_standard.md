# Reference standard for the repository (Phases 1–2)

This page records what was examined, what was found, and how the findings were
turned into the conventions used here. **Documented** marks facts read on public
pages on 26 November 2026. **Inference** marks conclusions drawn from them.

## 1. Supervisor's public code (Prof. Duccio Rocchini)

Documented:

- Profile: <https://github.com/ducciorocchini>. Full Professor, Department of
  Biological, Geological and Environmental Sciences, University of Bologna
  (<https://www.unibo.it/sitoweb/duccio.rocchini/en>). The repositories tab
  showed 130 public repositories, and the 30 most recently updated were
  examined.
- Code that accompanies papers is kept in separate repositories:
  - <https://github.com/ducciorocchini/paper_distribution_visualization> has
    numbered, lower-case scripts with underscores
    (`01_levelplot_snow.R` … `04_boxplot_classes_drone.R`) and a README that
    names the paper.
  - <https://github.com/ducciorocchini/im.fuzzy_paper> has `Code/`, `Data/` and
    `Output_maps/` folders and a README with sections on the function, its
    arguments, an example and **Reproducibility**. That section says where the
    scripts, inputs and outputs are, and asks that seeds be set for randomised
    analyses.
  - <https://github.com/ducciorocchini/Theoretical_Ecology_paper> separates
    "original rough code" from "final code for analysis" and a rendering
    script.
  - <https://github.com/ducciorocchini/imageRy_paper> has a README with a
    "Repository structure" section.
- Teaching repositories (for example
  <https://github.com/ducciorocchini/Spatial_Ecology_in_R_2026>) use `Code/`,
  `Data/` and Markdown notes, including a `data_availability.md`.
- None of the repositories examined showed a LICENSE or CITATION file at the top
  level.
- R packages in the same research group: `rasterdiv`
  (<https://github.com/mattmar/rasterdiv>) has the standard package layout and
  a README with installation and "Learn more" sections. `geodiv`
  (<https://github.com/bioXgeo/geodiv>) has a LICENSE file and a README
  example. `sdm` by B. Naimi (<https://github.com/babaknaimi/sdm>) has an
  installation section, and its README cites Naimi and Araújo (2016).

Not obtained: the publisher page of the reference article
(doi:10.1111/2041-210X.13677) returned HTTP 403 to automated access. The
thesis bibliography identifies this DOI as Smith et al. (2021), *The geodiv R
package: Tools for calculating gradient surface metrics*, Methods in Ecology
and Evolution 12, 2094–2100. The definition of Sq used here follows that
package.

## 2. Reference theses (Phase 2)

The PDFs in `Altre tesi di Duccio` (Zanetti, Dalla Vecchia, Ceola, Marchetto)
could not be read in this environment. No PDF text extractor (`pdftools`,
Poppler) was installed, and the embedded text streams were not decodable. No
public repositories linked to these theses were found among the repositories
examined. **This part of Phase 2 remains open.** Installing `pdftools`
(`install.packages("pdftools")`) would allow the comparison to be completed.
No claims about their content are made here.

## 3. Conventions adopted (inference from §1 and general reproducibility practice)

| Convention | Origin |
|---|---|
| A separate repository for the thesis code. README that names the thesis, the folder structure and how to reproduce the results | Paper repositories in §1 |
| Two-digit numbered, lower-case script names with underscores, in execution order | `paper_distribution_visualization` |
| Code, data and outputs kept in separate folders. Inputs referenced rather than copied | `im.fuzzy_paper` |
| Seeds set explicitly and listed in one place (`config/parameters.R`) | `im.fuzzy_paper` "Reproducibility" section |
| Exploratory and final code kept apart. The historical transcription is not mixed with the executable pipeline | `Theoretical_Ecology_paper` ("rough" versus "final" code) |
| A data-availability page | `Spatial_Ecology_in_R_2026` (`data_availability.md`) |
| CITATION.cff, and a licence chosen explicitly by the author | General practice. Not observed in the repositories examined, so the licence is left to the author (see README) |
| Every printed number traced to an output table (`config/thesis_reported_values.csv`) | Required by the thesis-repository brief |
