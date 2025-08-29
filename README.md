# Text Logs vs Visual Census: A Synthetic Benchmark for Reef Ecology

This project implements a comprehensive synthetic benchmark comparing traditional tabular ecological models with Regression Language Models (RLMs) for reef ecology assessment. The work demonstrates how text-based field observations can be converted to quantitative predictions using modern language models.

## Project Overview

The benchmark simulates a realistic marine protected area (MPA) monitoring scenario where:
- **Traditional approach**: Underwater Visual Census (UVC) generates tabular fish counts and benthic measurements
- **Text-based approach**: Field observers write qualitative text logs describing reef conditions
- **Comparison**: Both approaches predict the same ecological targets (fish biomass, coral cover)

This is the first systematic comparison of text-to-number regression vs. traditional tabular methods in ecological contexts, using Google's RegressLM architecture.

## Project Structure

### Core Analysis (`R/`)
- `targets_synth.R` - Synthetic data generation pipeline
- `targets_analysis.R` - Model training and evaluation pipeline  
- `sim_utils.R` - Ecological simulation utilities
- `uvc_generator.R` - UVC tabular data simulation
- `text_renderer.R` - Text log generation with multilingual support
- `models_tabular.R` - Tabular baselines (GLMNET, Random Forest, XGBoost)
- `rlm_interface.R` - RLM training and prediction interface
- `metrics_plots.R` - Visualization and performance metrics
- `features.R` - Feature engineering utilities
- `process_model.R` - Model processing and evaluation

### Python RLM Package (`pyrlm/`)
- `__init__.py` - Package initialization
- `data_prep.py` - Text data preprocessing for RLM
- `predict_rlm.py` - RLM inference pipeline
- `train_rlm.py` - RLM training utilities

### Data Pipeline (`data/`)
- `processed/` - Generated synthetic datasets
  - `truth.csv` - Ground truth ecological measurements
  - `text_logs.jsonl` - Synthetic text observations
  - `split_assignments.csv` - Train/validation/test splits
  - `uvc_tabular.csv` - Simulated UVC tabular data

### Analysis Outputs (`analysis/`)
- `config.yml` - Analysis configuration parameters
- `metrics_model_comparison.csv` - Performance comparison results
- `predictions_long.csv` - All model predictions in long format

### Visualizations (`figs/`)
- `figure_parity_biomass_all.png` - Prediction vs. truth scatter plots
- `figure_residuals_biomass_all.png` - Residual analysis plots
- `figure_model_rmse_bars.png` - RMSE comparison bar chart
- `figure_calibration_coral.png` - Calibration analysis for coral cover

### Manuscript (`manuscript/`)
- `manuscript.qmd` - Main manuscript file
- `sections/` - Individual manuscript sections (01-06)
- `references.bib` - Bibliography
- `ecology-letters.csl` - Citation style for Ecology Letters
- `reference.docx` - Word template for journal formatting
- `output/manuscript_ecol_lett.docx` - Final formatted manuscript

### Trained Models (`models/`)
- `rlm_main/` - Trained RLM model artifacts and checkpoints

### Automation (`scripts/`)
- `render_manuscript.R` - One-command manuscript rendering
- `rlm_analysis.R` - RLM-specific analysis pipeline

### Project Management
- `_targets.R` - Targets pipeline orchestration
- `Makefile` - Build automation for manuscript
- `setup.R` - Project initialization and dependencies
- `pyproject.toml` - Python package configuration
- `renv.lock` - R package version lock file

## How to Run

### Prerequisites
1. **Clone the repository:**
```bash
git clone https://github.com/Fabbiologia/RLM_ecology.git
cd RLM_ecology
```

2. **Set up R environment:**
```r
# Install renv if not already installed
if (!requireNamespace("renv", quietly = TRUE)) install.packages("renv")

# Restore R package environment
renv::restore()
```

3. **Set up Python environment:**
```bash
# Create virtual environment
python3 -m venv env

# Activate virtual environment
source env/bin/activate  # On Windows: env\Scripts\activate

# Install Python dependencies
pip install --upgrade pip
pip install -e .
```

### Workflow

#### 1. Complete Setup (One Command)
```r
# This will set up everything: R packages, Python environment, and run analysis
source("setup.R")
```

**OR** step-by-step:

#### 1a. Setup R Environment
```r
# Restore R environment from lockfile
renv::restore()
```

#### 1b. Setup Python Environment
```bash
# Run the Python setup script
./scripts/setup_python_env.sh
```

#### 2. Run Complete Analysis
```r
# Execute full pipeline (generates all models, figures, and processed data)
targets::tar_make()

# View pipeline status
targets::tar_visnetwork()
```

#### 3. Generate Manuscript
```r
# Render publication-ready manuscript
Rscript scripts/render_manuscript.R

# Alternative: use Make
make
```

### Quick Start
For a complete run from scratch:
```bash
# 1. Setup (one-time)
git clone https://github.com/Fabbiologia/RLM_ecology.git
cd RLM_ecology
python3 -m venv env
source env/bin/activate
pip install -e .

# 2. Run analysis
Rscript -e "renv::restore(); targets::tar_make()"

# 3. Generate manuscript
Rscript scripts/render_manuscript.R
```

## Key Results

The benchmark demonstrates:
- **Text-based RLMs** achieve competitive performance with traditional tabular methods
- **Multilingual text logs** can be effectively processed for quantitative prediction
- **Synthetic benchmarks** provide controlled evaluation of ecological modeling approaches
- **Reproducible workflows** enable systematic comparison of diverse modeling paradigms

## Technical Dependencies

### R Environment
- `targets` - Pipeline orchestration
- `dplyr`, `tidyr` - Data manipulation
- `ggplot2` - Visualization
- `ranger` - Random Forest
- `glmnet` - Regularized regression
- `xgboost` - Gradient boosting
- `reticulate` - Python interface
- `quarto` - Manuscript rendering

### Python Environment  
- `transformers` - Hugging Face model library
- `torch` - PyTorch deep learning
- `pandas`, `numpy` - Data processing
- `scikit-learn` - Machine learning utilities

### System Requirements
- R ≥ 4.0
- Python ≥ 3.8
- Quarto ≥ 1.3
- 8GB+ RAM recommended for RLM training

## Reproducibility

All analyses are fully reproducible via the `targets` pipeline:
- **renv** for R package version control
- **Synthetic data** for consistent benchmarking
- **Fixed random seeds** for deterministic results
- **Containerized Python environment** for RLM training

## Citation

This work demonstrates synthetic benchmarking methodology for comparing text-based and tabular approaches in ecological modeling, with applications to marine protected area monitoring and assessment.
