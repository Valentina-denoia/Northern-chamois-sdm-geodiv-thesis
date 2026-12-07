# Extracts Appendix A (from its heading to the Appendix B heading) from the thesis
# .docx: one text file per listing (original code lines) and a block inventory
# (paragraph index, style, text) used by build_appendix_A_docx.R.
# Usage: Rscript docs/appendix_A/extract_original_appendix_A.R <thesis.docx>

suppressPackageStartupMessages(library(xml2))
args <- commandArgs(trailingOnly = TRUE)
if (length(args) == 0) stop("Give the path of the thesis .docx file as the first argument.")
thesis_docx <- args[1]
out_dir <- file.path("docs", "appendix_A", "original")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

unpacked <- tempfile("thesis_docx_")
unzip(thesis_docx, exdir = unpacked)
document <- read_xml(file.path(unpacked, "word", "document.xml"))
ns <- xml_ns(document)
blocks <- xml_children(xml_find_first(document, "//w:body", ns))
paragraph_text <- function(node) {
  paste(xml_text(xml_find_all(node, ".//w:t | .//m:t", ns)), collapse = "")
}
texts <- vapply(blocks, paragraph_text, character(1))
start <- which(grepl("^Appendix A\\.", texts) & xml_name(blocks) == "p")[1]
end <- which(grepl("^Appendix B\\.", texts) & xml_name(blocks) == "p")[1] - 1L
stopifnot(!is.na(start), !is.na(end), end > start)

inventory <- data.frame(block = start:end, type = xml_name(blocks[start:end]),
                        style = vapply(blocks[start:end], function(b) {
                          s <- xml_find_first(b, "./w:pPr/w:pStyle", ns)
                          if (inherits(s, "xml_missing")) "" else xml_attr(s, "val")
                        }, character(1)),
                        text = substr(texts[start:end], 1, 120))
write.csv(inventory, file.path(out_dir, "appendix_A_blocks.csv"), row.names = FALSE)

listing <- 0L
for (i in start:end) {
  if (xml_name(blocks[[i]]) != "tbl") next
  listing <- listing + 1L
  lines <- vapply(xml_find_all(blocks[[i]], ".//w:tc//w:p", ns), function(p) {
    runs <- xml_find_all(p, ".//w:t | .//w:tab", ns)
    paste(vapply(runs, function(r) if (xml_name(r) == "tab") "\t" else xml_text(r), character(1)), collapse = "")
  }, character(1))
  writeLines(lines, file.path(out_dir, sprintf("listing_A%d_original.R", listing)), useBytes = TRUE)
}
cat("Appendix A blocks:", end - start + 1L, "| listings:", listing, "\n")
