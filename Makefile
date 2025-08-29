all: manuscript/output/manuscript.docx

manuscript/output/manuscript.docx: manuscript/manuscript.qmd manuscript/sections/*.qmd analysis/metrics_model_comparison.csv figs/*
	cd manuscript && quarto render manuscript.qmd --to docx
	mkdir -p manuscript/output
	mv manuscript/manuscript.docx manuscript/output/manuscript.docx

clean:
	rm -rf manuscript/output

.PHONY: all clean
