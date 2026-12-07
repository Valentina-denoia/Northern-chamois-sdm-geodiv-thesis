# Builds the revised Appendix A as an editable Word file from the thesis .docx.
#
# Formatting of the thesis (styles, fonts, page set-up) is kept by editing the
# original WordprocessingML. Every change is visible:
#   - added or modified text: yellow highlight;
#   - deleted text: yellow highlight with strikethrough;
#   - listing lines: line-level comparison of the original listing (extracted by
#     extract_original_appendix_A.R) with docs/appendix_A/revised/listing_A<n>.R.
# A clean copy (deletions removed, no highlight) is written alongside.
# Usage: Rscript docs/appendix_A/build_appendix_A_docx.R <thesis.docx>

suppressPackageStartupMessages(library(xml2))
args <- commandArgs(trailingOnly = TRUE)
if (length(args) == 0) stop("Give the path of the thesis .docx file as the first argument.")
thesis_docx <- args[1]
appendix_dir <- file.path("docs", "appendix_A")
source(file.path(appendix_dir, "appendix_A_text_edits.R"))  # defines TEXT_EDITS and NOTE_TEXT

unpacked <- tempfile("appendix_docx_")
unzip(thesis_docx, exdir = unpacked)
document_path <- file.path(unpacked, "word", "document.xml")
document_text <- paste(readLines(document_path, encoding = "UTF-8", warn = FALSE), collapse = "\n")
root_open <- regmatches(document_text, regexpr("<w:document[^>]*>", document_text))
namespace_declarations <- paste(regmatches(root_open, gregexpr("xmlns:[A-Za-z0-9]+=\"[^\"]*\"", root_open))[[1]],
                                collapse = " ")
document <- read_xml(document_path)
ns <- xml_ns(document)
blocks <- xml_children(xml_find_first(document, "//w:body", ns))
block_text <- function(node) paste(xml_text(xml_find_all(node, ".//w:t | .//m:t", ns)), collapse = "")
texts <- vapply(blocks, block_text, character(1))
start <- which(grepl("^Appendix A\\.", texts) & xml_name(blocks) == "p")[1]
end <- which(grepl("^Appendix B\\.", texts) & xml_name(blocks) == "p")[1] - 1L
section_properties <- as.character(xml_find_first(document, "//w:body/w:sectPr", ns))

# ---- XML helpers --------------------------------------------------------------------
escape_xml <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}
wrap <- function(fragment) read_xml(paste0("<root ", namespace_declarations, ">", fragment, "</root>"))
unwrap <- function(root) paste(vapply(xml_children(root), as.character, character(1)), collapse = "")

rpr_order <- c("rStyle", "rFonts", "b", "bCs", "i", "iCs", "caps", "smallCaps", "strike", "dstrike", "outline",
               "shadow", "emboss", "imprint", "noProof", "snapToGrid", "vanish", "webHidden", "color", "spacing",
               "w", "kern", "position", "sz", "szCs", "highlight", "u", "effect", "bdr", "shd", "fitText",
               "vertAlign", "rtl", "cs", "em", "lang", "eastAsianLayout", "specVanish", "oMath")
# Run properties with optional yellow highlight and strikethrough, children in schema order.
marked_rpr <- function(rpr_xml, highlight, strike) {
  if (!nzchar(rpr_xml)) rpr_xml <- "<w:rPr/>"
  root <- wrap(rpr_xml)
  rpr <- xml_child(root, 1)
  for (child in xml_children(rpr)) if (xml_name(child) %in% c("highlight", "strike")) xml_remove(child)
  if (strike) xml_add_child(rpr, "w:strike")
  if (highlight) xml_add_child(rpr, "w:highlight", "w:val" = "yellow")
  children <- vapply(xml_children(rpr), as.character, character(1))
  positions <- match(xml_name(xml_children(rpr)), rpr_order)
  positions[is.na(positions)] <- length(rpr_order) + 1L
  paste0("<w:rPr>", paste(children[order(positions)], collapse = ""), "</w:rPr>")
}
text_run <- function(text, rpr_xml, highlight = FALSE, strike = FALSE, leading_tab = FALSE) {
  paste0("<w:r>", marked_rpr(rpr_xml, highlight, strike), if (leading_tab) "<w:tab/>" else "",
         "<w:t xml:space=\"preserve\">", escape_xml(text), "</w:t></w:r>")
}

# Merge adjacent text-only runs with identical properties so that phrases can be found.
merge_runs <- function(paragraph) {
  runs <- xml_find_all(paragraph, "./w:r", ns)
  previous <- NULL
  for (run in runs) {
    children <- xml_name(xml_children(run))
    if (!all(children %in% c("rPr", "t"))) { previous <- NULL; next }
    rpr <- xml_find_first(run, "./w:rPr", ns)
    key <- if (inherits(rpr, "xml_missing")) "" else as.character(rpr)
    if (!is.null(previous) && identical(previous$key, key)) {
      previous_text <- xml_find_first(previous$run, "./w:t", ns)
      xml_text(previous_text) <- paste0(xml_text(previous_text), paste(xml_text(xml_find_all(run, "./w:t", ns)), collapse = ""))
      xml_attr(previous_text, "xml:space") <- "preserve"
      xml_remove(run)
    } else {
      previous <- list(run = run, key = key)
    }
  }
  invisible(paragraph)
}

# Apply one paragraph edit: list(type = "append" | "replace" | "style", ...).
apply_edit <- function(paragraph, edit, highlight) {
  if (edit$type == "style") {
    style <- xml_find_first(paragraph, "./w:pPr/w:pStyle", ns)
    xml_attr(style, "w:val") <- edit$style
    return(invisible(paragraph))
  }
  runs <- xml_find_all(paragraph, "./w:r[w:t]", ns)
  if (edit$type == "replace_from") {
    # Everything from 'from' to the end of the paragraph is deleted (across runs),
    # then 'new' is appended.
    found <- FALSE
    first_rpr <- ""
    for (run in runs) {
      rpr <- xml_find_first(run, "./w:rPr", ns)
      rpr_xml <- if (inherits(rpr, "xml_missing")) "" else as.character(rpr)
      run_text <- paste(xml_text(xml_find_all(run, "./w:t", ns)), collapse = "")
      if (!found) {
        position <- regexpr(edit$from, run_text, fixed = TRUE)
        if (position < 0) next
        found <- TRUE
        first_rpr <- rpr_xml
        before <- substr(run_text, 1, position - 1L)
        tail_text <- substr(run_text, position, nchar(run_text))
        pieces <- c(if (nzchar(before)) text_run(before, rpr_xml),
                    if (highlight) text_run(tail_text, rpr_xml, highlight = TRUE, strike = TRUE))
        for (piece in rev(pieces)) xml_add_sibling(run, xml_child(wrap(piece), 1), .where = "after")
        xml_remove(run)
      } else if (highlight) {
        replacement <- xml_child(wrap(text_run(run_text, rpr_xml, highlight = TRUE, strike = TRUE)), 1)
        xml_replace(run, replacement)
      } else {
        xml_remove(run)
      }
    }
    if (!found) stop("Text not found: ", substr(edit$from, 1, 60))
    remaining <- xml_find_all(paragraph, "./w:r", ns)
    xml_add_sibling(remaining[[length(remaining)]],
                    xml_child(wrap(text_run(edit$new, first_rpr, highlight = highlight)), 1), .where = "after")
    return(invisible(paragraph))
  }
  if (edit$type == "append") {
    last <- runs[[length(runs)]]
    rpr <- xml_find_first(last, "./w:rPr", ns)
    rpr_xml <- if (inherits(rpr, "xml_missing")) "" else as.character(rpr)
    xml_add_sibling(last, xml_child(wrap(text_run(edit$text, rpr_xml, highlight)), 1), .where = "after")
    return(invisible(paragraph))
  }
  for (run in runs) {
    run_text <- paste(xml_text(xml_find_all(run, "./w:t", ns)), collapse = "")
    position <- regexpr(edit$old, run_text, fixed = TRUE)
    if (position < 0) next
    rpr <- xml_find_first(run, "./w:rPr", ns)
    rpr_xml <- if (inherits(rpr, "xml_missing")) "" else as.character(rpr)
    before <- substr(run_text, 1, position - 1L)
    after <- substr(run_text, position + nchar(edit$old), nchar(run_text))
    pieces <- c(if (nzchar(before)) text_run(before, rpr_xml),
                if (highlight) text_run(edit$old, rpr_xml, highlight = TRUE, strike = TRUE),
                if (nzchar(edit$new)) text_run(edit$new, rpr_xml, highlight = highlight),
                if (nzchar(after)) text_run(after, rpr_xml))
    for (piece in rev(pieces)) xml_add_sibling(run, xml_child(wrap(piece), 1), .where = "after")
    xml_remove(run)
    return(invisible(paragraph))
  }
  stop("Text to replace not found: ", substr(edit$old, 1, 60))
}

# Longest-common-subsequence comparison of two character vectors.
line_diff <- function(old, new) {
  n <- length(old); m <- length(new)
  lcs <- matrix(0L, n + 1L, m + 1L)
  for (i in rev(seq_len(n))) for (j in rev(seq_len(m))) {
    lcs[i, j] <- if (old[i] == new[j]) lcs[i + 1L, j + 1L] + 1L else max(lcs[i + 1L, j], lcs[i, j + 1L])
  }
  i <- 1L; j <- 1L; out <- list()
  while (i <= n || j <= m) {
    if (i <= n && j <= m && old[i] == new[j]) { out[[length(out) + 1L]] <- c("keep", new[j]); i <- i + 1L; j <- j + 1L }
    else if (j <= m && (i > n || lcs[i, j + 1L] >= lcs[i + 1L, j])) { out[[length(out) + 1L]] <- c("add", new[j]); j <- j + 1L }
    else { out[[length(out) + 1L]] <- c("del", old[i]); i <- i + 1L }
  }
  do.call(rbind, out)
}

rebuild_listing <- function(table_node, listing_number, highlight) {
  listing_table <- xml_child(wrap(as.character(table_node)), 1)
  cell <- xml_find_first(listing_table, ".//w:tc", ns)
  paragraphs <- xml_find_all(cell, "./w:p", ns)
  ppr <- xml_find_first(paragraphs[[1]], "./w:pPr", ns)
  ppr_xml <- if (inherits(ppr, "xml_missing")) "" else as.character(ppr)
  template_run <- xml_find_first(cell, ".//w:r[w:t]", ns)
  rpr <- xml_find_first(template_run, "./w:rPr", ns)
  rpr_xml <- if (inherits(rpr, "xml_missing")) "" else as.character(rpr)
  old_lines <- sub("^\t", "", readLines(file.path(appendix_dir, "original", sprintf("listing_A%d_original.R", listing_number)),
                                        encoding = "UTF-8", warn = FALSE))
  new_lines <- readLines(file.path(appendix_dir, "revised", sprintf("listing_A%d.R", listing_number)),
                         encoding = "UTF-8", warn = FALSE)
  diff <- line_diff(sub("\\s+$", "", old_lines), sub("\\s+$", "", new_lines))
  if (!highlight) diff <- diff[diff[, 1] != "del", , drop = FALSE]
  new_paragraphs <- vapply(seq_len(nrow(diff)), function(k) {
    op <- diff[k, 1]
    paste0("<w:p>", ppr_xml, text_run(diff[k, 2], rpr_xml, highlight = highlight && op != "keep",
                                      strike = highlight && op == "del", leading_tab = TRUE), "</w:p>")
  }, character(1))
  for (p in paragraphs) xml_remove(p)
  for (p in new_paragraphs) xml_add_child(cell, xml_child(wrap(p), 1))
  list(xml = as.character(listing_table), changes = table(factor(diff[, 1], c("keep", "add", "del"))))
}

build <- function(highlight, output_path) {
  pieces <- character()
  listing_number <- 0L
  change_log <- list()
  for (i in start:end) {
    node <- blocks[[i]]
    if (xml_name(node) == "tbl") {
      listing_number <- listing_number + 1L
      rebuilt <- rebuild_listing(node, listing_number, highlight)
      pieces <- c(pieces, rebuilt$xml)
      change_log[[length(change_log) + 1L]] <- data.frame(listing = paste0("A.", listing_number),
                                                         unchanged = rebuilt$changes[["keep"]],
                                                         added = rebuilt$changes[["add"]],
                                                         deleted = rebuilt$changes[["del"]])
      next
    }
    has_drawing <- length(xml_find_all(node, ".//w:drawing", ns)) > 0
    if (!nzchar(trimws(texts[i])) && !has_drawing) next  # empty spacer paragraphs removed
    paragraph <- xml_child(wrap(as.character(node)), 1)
    edits <- TEXT_EDITS[[as.character(i - start + 1L)]]
    if (!is.null(edits)) {
      merge_runs(paragraph)
      for (edit in edits) apply_edit(paragraph, edit, highlight)
    }
    pieces <- c(pieces, as.character(paragraph))
    if (i == start) {
      note_rpr <- "<w:rPr><w:i/></w:rPr>"
      pieces <- c(pieces, paste0("<w:p><w:pPr><w:pStyle w:val=\"NormaleWeb\"/></w:pPr>",
                                 text_run(if (highlight) NOTE_TEXT$highlighted else NOTE_TEXT$clean, note_rpr,
                                          highlight = highlight), "</w:p>"))
    }
  }
  body <- paste0(root_open, "<w:body>", paste(pieces, collapse = ""), section_properties, "</w:body></w:document>")
  new_document <- read_xml(paste0('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>', body))
  package_dir <- tempfile("appendix_package_")
  dir.create(package_dir)
  file.copy(list.files(unpacked, full.names = TRUE, all.files = TRUE, no.. = TRUE), package_dir, recursive = TRUE)
  write_xml(new_document, file.path(package_dir, "word", "document.xml"), options = "no_declaration")
  writeLines(c('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
               readLines(file.path(package_dir, "word", "document.xml"), encoding = "UTF-8", warn = FALSE)),
             file.path(package_dir, "word", "document.xml"), useBytes = TRUE)
  # Remove images of the full thesis that Appendix A does not use.
  rels_path <- file.path(package_dir, "word", "_rels", "document.xml.rels")
  rels <- read_xml(rels_path)
  for (relationship in xml_children(rels)) {
    if (!grepl("/image$", xml_attr(relationship, "Type"))) next
    if (grepl(paste0("\"", xml_attr(relationship, "Id"), "\""), body, fixed = TRUE)) next
    unlink(file.path(package_dir, "word", xml_attr(relationship, "Target")))
    xml_remove(relationship)
  }
  write_xml(rels, rels_path)
  if (file.exists(output_path)) file.remove(output_path)
  zip_command <- sprintf(paste0("Add-Type -AssemblyName System.IO.Compression.FileSystem; ",
                                "[System.IO.Compression.ZipFile]::CreateFromDirectory('%s', '%s')"),
                         normalizePath(package_dir), normalizePath(output_path, mustWork = FALSE))
  status <- system2("powershell", c("-NoProfile", "-Command", shQuote(zip_command, type = "cmd")))
  stopifnot(status == 0, file.exists(output_path))
  do.call(rbind, change_log)
}

changes <- build(TRUE, file.path(appendix_dir, "Appendix_A_revised_highlighted.docx"))
build(FALSE, file.path(appendix_dir, "Appendix_A_revised_clean.docx"))
write.csv(changes, file.path(appendix_dir, "listing_changes.csv"), row.names = FALSE)
print(changes)

# Structural check: the generated document parses and contains every listing.
check_dir <- tempfile("appendix_check_")
unzip(file.path(appendix_dir, "Appendix_A_revised_highlighted.docx"), exdir = check_dir)
check <- read_xml(file.path(check_dir, "word", "document.xml"))
cat("Tables in revised document:", length(xml_find_all(check, "//w:tbl", ns)),
    "| highlighted runs:", length(xml_find_all(check, "//w:highlight", ns)),
    "| struck runs:", length(xml_find_all(check, "//w:strike", ns)), "\n")
