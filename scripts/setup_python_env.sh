#!/bin/bash
# Python environment setup script
# This script creates the Python virtual environment and installs all dependencies

set -e  # Exit on any error

echo "=== Setting up Python Environment ==="

# Remove existing environment if it exists
if [ -d "env" ]; then
    echo "Removing existing Python environment..."
    rm -rf env
fi

# Create new virtual environment
echo "Creating Python virtual environment..."
python -m venv env

# Activate environment and upgrade pip
echo "Activating environment and upgrading pip..."
source env/bin/activate
pip install --upgrade pip

# Install the package in development mode
echo "Installing pyrlm package..."
pip install -e .

# Install additional dependencies if requirements.txt exists
if [ -f "requirements.txt" ]; then
    echo "Installing additional requirements..."
    pip install -r requirements.txt
fi

echo "Python environment setup complete!"
echo "To activate: source env/bin/activate"
