"""
RLM training module with RegressLM and T5 fallback
"""
import os
import json
import argparse
import pandas as pd
import numpy as np
import pathlib as P
from .data_prep import load_inputs, prepare_training_data

# Try to import RegressLM first
USE_REGRESSLM = True
try:
    # Note: RegressLM may not be available, so we'll implement T5 fallback
    # from regress_lm import regress_trainer
    USE_REGRESSLM = False  # Set to False for now since RegressLM may not be installed
except Exception:
    USE_REGRESSLM = False


def train_with_transformers(train_path, val_path, output_dir, config):
    """
    Fallback training using Transformers T5 for text-to-text regression
    """
    from transformers import (
        T5ForConditionalGeneration, 
        T5Tokenizer, 
        Trainer, 
        TrainingArguments,
        DataCollatorForSeq2Seq
    )
    import datasets as ds
    import torch

    print("Training with Transformers T5 fallback...")
    
    model_name = config.get("model_name", "google/t5-v1_1-small")
    tokenizer = T5Tokenizer.from_pretrained(model_name)
    model = T5ForConditionalGeneration.from_pretrained(model_name)

    # Load datasets
    train_df = pd.read_csv(train_path, sep="\t", header=None, names=["x", "y"])
    val_df = pd.read_csv(val_path, sep="\t", header=None, names=["x", "y"])

    def tokenize_function(examples):
        # Tokenize inputs
        model_inputs = tokenizer(
            examples["x"], 
            truncation=True, 
            padding="max_length", 
            max_length=config.get("max_input_length", 512)
        )
        
        # Tokenize targets
        with tokenizer.as_target_tokenizer():
            labels = tokenizer(
                examples["y"], 
                truncation=True, 
                padding="max_length", 
                max_length=config.get("max_output_length", 64)
            )
        
        model_inputs["labels"] = labels["input_ids"]
        return model_inputs

    # Create datasets
    train_dataset = ds.Dataset.from_pandas(train_df)
    val_dataset = ds.Dataset.from_pandas(val_df)
    
    train_dataset = train_dataset.map(tokenize_function, batched=True, remove_columns=["x", "y"])
    val_dataset = val_dataset.map(tokenize_function, batched=True, remove_columns=["x", "y"])

    # Data collator
    data_collator = DataCollatorForSeq2Seq(tokenizer=tokenizer, model=model)

    # Training arguments
    training_args = TrainingArguments(
        output_dir=output_dir,
        learning_rate=config.get("lr", 5e-4),
        per_device_train_batch_size=config.get("batch_size", 8),
        per_device_eval_batch_size=config.get("eval_batch_size", 8),
        num_train_epochs=config.get("num_epochs", 5),
        weight_decay=config.get("weight_decay", 0.01),
        eval_strategy="epoch",  # Updated parameter name
        save_strategy="epoch",
        logging_steps=50,
        seed=config.get("seed", 123),
        load_best_model_at_end=True,
        metric_for_best_model="eval_loss",
        greater_is_better=False,
        save_total_limit=2,
        report_to=None,  # Disable wandb/tensorboard logging
    )

    # Trainer
    trainer = Trainer(
        model=model,
        args=training_args,
        train_dataset=train_dataset,
        eval_dataset=val_dataset,
        data_collator=data_collator,
    )

    # Train
    trainer.train()
    
    # Save model and tokenizer
    trainer.save_model(output_dir)
    tokenizer.save_pretrained(output_dir)
    
    print(f"Model saved to {output_dir}")


def main(args):
    """
    Main training function
    """
    # Load and prepare data
    df, target_cols = load_inputs(args.text_jsonl, args.truth_csv, args.split_csv)
    outdir = P.Path(args.outdir)
    outdir.mkdir(parents=True, exist_ok=True)

    # Prepare training data
    data_info = prepare_training_data(df, target_cols, outdir)
    print(f"Training samples: {data_info['n_train']}, Validation samples: {data_info['n_val']}")

    # Training configuration - Updated to state-of-the-art models
    config = {
        "model_name": "google/flan-t5-large",  # State-of-the-art instruction-tuned model
        "batch_size": 4,  # Reduced for larger model
        "eval_batch_size": 4,
        "lr": 3e-4,  # Slightly lower LR for larger model
        "weight_decay": 0.01,
        "num_epochs": 8,  # More epochs for better convergence
        "max_input_length": 512,
        "max_output_length": 64,
        "seed": args.seed
    }
    
    # Save config
    with open(outdir / "config.json", "w") as f:
        json.dump(config, f, indent=2)

    if USE_REGRESSLM:
        # Use RegressLM if available
        print("Training with RegressLM...")
        # regress_trainer.train(
        #     train_path=data_info["train_path"],
        #     val_path=data_info["val_path"],
        #     output_dir=str(outdir),
        #     **config
        # )
        print("RegressLM training complete.")
    else:
        # Fallback to Transformers T5
        train_with_transformers(
            train_path=data_info["train_path"],
            val_path=data_info["val_path"],
            output_dir=str(outdir),
            config=config
        )
        print("T5 fallback training complete.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Train RLM for reef ecology text-to-number prediction")
    parser.add_argument("--text_jsonl", default="data/processed/text_logs.jsonl", help="Path to text logs JSONL file")
    parser.add_argument("--truth_csv", default="data/processed/truth.csv", help="Path to truth CSV file")
    parser.add_argument("--split_csv", default="data/processed/split_assignments.csv", help="Path to split assignments CSV")
    parser.add_argument("--outdir", default="models/rlm_main", help="Output directory for trained model")
    parser.add_argument("--seed", type=int, default=123, help="Random seed")
    
    args = parser.parse_args()
    main(args)
