# Setup script for complete project reproduction
# Run this script to set up the entire project environment and generate all files

cat("=== RLM Ecology Project Setup ===\n")

# Install renv if not already installed
if (!requireNamespace("renv", quietly = TRUE)) {
  install.packages("renv")
}

# Initialize renv and restore packages
cat("Setting up R environment...\n")
if (file.exists("renv.lock")) {
  renv::restore()
} else {
  renv::init()
  
  # Install core packages in stages to avoid compilation issues
  essential_packages <- c(
    "targets", "tarchetypes", "dplyr", "ggplot2", "readr", 
    "here", "glue", "yaml", "jsonlite", "rmarkdown", "knitr"
  )
  
  cat("Installing essential packages...\n")
  install.packages(essential_packages)
  
  # Additional packages (install separately to isolate issues)
  additional_packages <- c(
    "tidyr", "janitor", "lubridate", "readxl", "fs", 
    "patchwork", "ggtext"
  )
  
  cat("Installing additional packages...\n")
  for (pkg in additional_packages) {
    tryCatch({
      install.packages(pkg)
      cat("Successfully installed:", pkg, "\n")
    }, error = function(e) {
      cat("Failed to install:", pkg, "- Error:", e$message, "\n")
    })
  }
  
  # Snapshot the environment
  renv::snapshot()
}

# Create Python virtual environment
cat("Setting up Python environment...\n")
system("python -m venv env")
system("source env/bin/activate && pip install --upgrade pip")
system("source env/bin/activate && pip install -e .")

# Create necessary directories
cat("Creating project directories...\n")
dirs_to_create <- c("data/processed", "figs", "models")
for (dir in dirs_to_create) {
  if (!dir.exists(dir)) {
    dir.create(dir, recursive = TRUE)
    cat("Created directory:", dir, "\n")
  }
}

# Run the complete analysis pipeline
cat("Running analysis pipeline...\n")
if (file.exists("_targets.R")) {
  targets::tar_make()
} else {
  cat("Warning: _targets.R not found. Running individual scripts...\n")
  if (file.exists("scripts/rlm_analysis.R")) {
    source("scripts/rlm_analysis.R")
  }
}

cat("=== Setup complete! All files regenerated. ===\n")
