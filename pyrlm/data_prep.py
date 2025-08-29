"""
Data preparation module for RLM text-to-number regression
"""
import json
import pandas as pd
import numpy as np
import pathlib as P


def load_inputs(text_jsonl, truth_csv, split_csv):
    """
    Load and join text logs, truth data, and split assignments
    
    Returns:
        df: Combined dataframe with text inputs and numeric targets
        target_cols: List of target column names for regression
    """
    # Load text logs
    texts = []
    with open(text_jsonl, "r", encoding="utf-8") as f:
        for line in f:
            texts.append(json.loads(line))
    df_text = pd.DataFrame(texts)
    
    # Load truth and split data
    df_truth = pd.read_csv(truth_csv)
    df_split = pd.read_csv(split_csv)

    # Ensure consistent data types for merge keys
    df_truth["time_id"] = df_truth["time_id"].astype(str)
    df_text["time_id"] = df_text["time_id"].astype(str)
    
    # Join datasets - keep only rows present in both
    df = (df_truth.merge(df_text, on=["st_id", "site_id", "mpa_id", "time_id"], how="inner")
                  .merge(df_split[["st_id", "split"]], on="st_id", how="left"))
    
    # Define target columns for regression (extendable)
    target_cols = ["biomass_total", "biomass_apex", "biomass_herb", "coral_cover", "pred_herb_ratio"]
    df = df.dropna(subset=["text"] + target_cols)

    # Format targets as JSON string for text-to-text regression
    def make_y(row):
        return json.dumps({k: float(row[k]) for k in target_cols})
    df["y"] = df.apply(make_y, axis=1)

    # Create structured text input with minimal prompt format
    df["x"] = (
        "reef_log\n"
        + "site=" + df["site_id"] + "; time=" + df["time_id"].astype(str)
        + "; visibility=" + df.get("visibility", pd.Series(["NA"] * len(df))).astype(str)
        + "; text=" + df["text"].astype(str)
    )
    
    return df, target_cols


def prepare_training_data(df, target_cols, output_dir):
    """
    Prepare training and validation datasets in TSV format
    """
    output_dir = P.Path(output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    
    # Split data
    train_df = df[df["split"] == "train"][["x", "y"]]
    val_df = df[df["split"] == "val"][["x", "y"]]
    
    # Save as TSV files (expected format for many seq2seq trainers)
    train_df.to_csv(output_dir / "train.tsv", sep="\t", index=False, header=False)
    val_df.to_csv(output_dir / "val.tsv", sep="\t", index=False, header=False)
    
    return {
        "train_path": str(output_dir / "train.tsv"),
        "val_path": str(output_dir / "val.tsv"),
        "n_train": len(train_df),
        "n_val": len(val_df)
    }
