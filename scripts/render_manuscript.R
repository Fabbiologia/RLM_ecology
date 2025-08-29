#!/usr/bin/env Rscript
# Render manuscript to Word with Ecology Letters styling

dir.create("manuscript/output", showWarnings = FALSE)
setwd("manuscript")
system("quarto render manuscript.qmd --to docx")
system("mv manuscript.docx output/manuscript_ecol_lett.docx")
cat("Rendered manuscript/output/manuscript_ecol_lett.docx\n")
