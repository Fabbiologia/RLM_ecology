"""
RLM prediction module with RegressLM and T5 fallback
"""
import json
import argparse
import pandas as pd
import numpy as np
import pathlib as P
from .data_prep import load_inputs

# Try to import RegressLM first
USE_REGRESSLM = True
try:
    # Note: RegressLM may not be available, so we'll implement T5 fallback
    # from regress_lm import regress_infer
    USE_REGRESSLM = False  # Set to False for now since RegressLM may not be installed
except Exception:
    USE_REGRESSLM = False


def predict_with_transformers(model_dir, inputs, max_output_length=64, batch_size=16):
    """
    Fallback prediction using Transformers T5
    """
    from transformers import T5ForConditionalGeneration, T5Tokenizer
    import torch
    
    print(f"Loading T5 model from {model_dir}...")
    tokenizer = T5Tokenizer.from_pretrained(model_dir)
    model = T5ForConditionalGeneration.from_pretrained(model_dir)
    model.eval()
    
    predictions = []
    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    model.to(device)
    
    print(f"Generating predictions for {len(inputs)} samples...")
    
    # Process in batches
    for i in range(0, len(inputs), batch_size):
        batch_inputs = inputs[i:i + batch_size]
        
        # Tokenize batch
        encoded = tokenizer(
            batch_inputs,
            return_tensors="pt",
            truncation=True,
            padding=True,
            max_length=512
        ).to(device)
        
        # Generate predictions
        with torch.no_grad():
            generated = model.generate(
                **encoded,
                max_new_tokens=max_output_length,
                num_beams=1,  # Greedy decoding for consistency
                do_sample=False,
                early_stopping=True,
                pad_token_id=tokenizer.pad_token_id,
                eos_token_id=tokenizer.eos_token_id
            )
        
        # Decode predictions
        batch_preds = tokenizer.batch_decode(generated, skip_special_tokens=True)
        predictions.extend(batch_preds)
        
        if (i // batch_size + 1) % 10 == 0:
            print(f"Processed {i + len(batch_inputs)}/{len(inputs)} samples")
    
    return predictions


def main(args):
    """
    Main prediction function
    """
    # Load data
    df, target_cols = load_inputs(args.text_jsonl, args.truth_csv, args.split_csv)
    model_dir = P.Path(args.model_dir)
    outdir = P.Path(args.outdir)
    outdir.mkdir(parents=True, exist_ok=True)

    print(f"Loaded {len(df)} samples")
    print(f"Target columns: {target_cols}")

    if USE_REGRESSLM:
        # Use RegressLM if available
        print("Predicting with RegressLM...")
        predictions = []
        for split in ["val", "test"]:
            sub = df[df["split"] == split].copy()
            if len(sub) == 0:
                continue
                
            print(f"Predicting {len(sub)} {split} samples...")
            # yhat_text = regress_infer.predict(
            #     model_dir=str(model_dir),
            #     inputs=sub["x"].tolist(),
            #     max_output_length=64,
            #     batch_size=16
            # )
            # sub["yhat"] = yhat_text
            # predictions.append(sub)
        
        if predictions:
            pred_df = pd.concat(predictions, ignore_index=True)
        else:
            pred_df = pd.DataFrame()
    else:
        # Fallback to Transformers T5
        print("Predicting with T5 fallback...")
        predictions = []
        for split in ["val", "test"]:
            sub = df[df["split"] == split].copy()
            if len(sub) == 0:
                continue
                
            print(f"Predicting {len(sub)} {split} samples...")
            yhat_text = predict_with_transformers(
                model_dir=str(model_dir),
                inputs=sub["x"].tolist(),
                max_output_length=64,
                batch_size=16
            )
            sub["yhat"] = yhat_text
            predictions.append(sub)
        
        if predictions:
            pred_df = pd.concat(predictions, ignore_index=True)
        else:
            pred_df = pd.DataFrame()

    if len(pred_df) == 0:
        print("No predictions generated!")
        return

    # Parse JSON-like outputs into numeric columns; handle errors gracefully
    def parse_json_safe(s):
        try:
            return json.loads(s)
        except Exception:
            # Try to extract numbers from malformed JSON
            try:
                # Simple fallback: look for key-value patterns
                import re
                numbers = {}
                for col in target_cols:
                    pattern = rf'"{col}":\s*([0-9.-]+)'
                    match = re.search(pattern, str(s))
                    if match:
                        numbers[col] = float(match.group(1))
                return numbers
            except Exception:
                return {}

    print("Parsing predictions...")
    parsed = pred_df["yhat"].apply(parse_json_safe)
    
    # Create prediction columns
    for k in target_cols:
        pred_df[f"pred_{k}"] = parsed.apply(lambda d: float(d.get(k, float("nan"))))

    # Save predictions
    pred_path = outdir / "rlm_predictions.csv"
    pred_df.to_csv(pred_path, index=False)
    print(f"Predictions saved to {pred_path}")
    
    # Print summary statistics
    print("\nPrediction Summary:")
    for col in target_cols:
        pred_col = f"pred_{col}"
        if pred_col in pred_df.columns:
            n_valid = pred_df[pred_col].notna().sum()
            n_total = len(pred_df)
            print(f"  {col}: {n_valid}/{n_total} valid predictions ({n_valid/n_total*100:.1f}%)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Generate RLM predictions for reef ecology data")
    parser.add_argument("--text_jsonl", default="data/processed/text_logs.jsonl", help="Path to text logs JSONL file")
    parser.add_argument("--truth_csv", default="data/processed/truth.csv", help="Path to truth CSV file")
    parser.add_argument("--split_csv", default="data/processed/split_assignments.csv", help="Path to split assignments CSV")
    parser.add_argument("--model_dir", default="models/rlm_main", help="Path to trained model directory")
    parser.add_argument("--outdir", default="models/rlm_main", help="Output directory for predictions")
    
    args = parser.parse_args()
    main(args)
