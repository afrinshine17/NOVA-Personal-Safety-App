"""
NOVA Model Training & Evaluation Pipeline
Trains baseline Logistic Regression and Champion Random Forest models,
tunes decision thresholds on validation subjects, evaluates on held-out test subjects,
and exports model weights and evaluation artifacts for on-device Dart execution.
"""

import json
import os
import numpy as np
from sklearn.linear_model import LogisticRegression
from sklearn.ensemble import RandomForestClassifier
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import (
    accuracy_score,
    precision_score,
    recall_score,
    f1_score,
    confusion_matrix,
    classification_report
)

from dataset import build_benchmark_dataset, TRAIN_SUBJECTS, VAL_SUBJECTS, TEST_SUBJECTS
from features import FEATURE_NAMES


def train_and_export():
    print("=" * 60)
    print("NOVA DATA SCIENCE LAB — INDEPENDENT AUDIT & MODEL TRAINING")
    print("=" * 60)

    # 1. Build participant-split dataset with provenance
    print(f"[1/5] Building dataset with subject-wise splits...")
    print(f"      Train subjects ({len(TRAIN_SUBJECTS)}): {', '.join(TRAIN_SUBJECTS[:6])}...")
    print(f"      Val subjects   ({len(VAL_SUBJECTS)}): {', '.join(VAL_SUBJECTS)}")
    print(f"      Test subjects  ({len(TEST_SUBJECTS)}): {', '.join(TEST_SUBJECTS)}")

    X_train, y_train, X_val, y_val, X_test, y_test, provenance = build_benchmark_dataset(
        samples_per_subject=40,
        random_seed=42
    )
    print(f"      Provenance: {provenance['source']}")
    print(f"      Samples: Train={X_train.shape[0]}, Val={X_val.shape[0]}, Test={X_test.shape[0]}")

    # 2. Fit standard scaler on training data ONLY to prevent information leakage
    print("[2/5] Standardizing features (fit on train split only)...")
    scaler = StandardScaler()
    X_train_scaled = scaler.fit_transform(X_train)
    X_val_scaled = scaler.transform(X_val)
    X_test_scaled = scaler.transform(X_test)

    # 3. Train Baseline Classifier (Logistic Regression L2)
    print("[3/5] Training Baseline: Logistic Regression (L2)...")
    baseline = LogisticRegression(C=1.0, max_iter=500, random_state=42)
    baseline.fit(X_train_scaled, y_train)
    y_pred_base = baseline.predict(X_test_scaled)
    base_acc = accuracy_score(y_test, y_pred_base)
    base_prec = precision_score(y_test, y_pred_base, zero_division=0)
    base_rec = recall_score(y_test, y_pred_base, zero_division=0)
    base_f1 = f1_score(y_test, y_pred_base, zero_division=0)
    print(f"      Baseline Test Accuracy: {base_acc * 100:.2f}%, F1: {base_f1 * 100:.2f}%, Recall: {base_rec * 100:.2f}%")

    # 4. Train Champion Classifier (Random Forest)
    print("[4/5] Training Champion: Random Forest Classifier (50 trees, max_depth=6)...")
    champion = RandomForestClassifier(
        n_estimators=50,
        max_depth=6,
        min_samples_split=4,
        random_state=42
    )
    champion.fit(X_train_scaled, y_train)

    # Tune decision threshold on Validation set to prioritize high recall (> 94%)
    val_probs = champion.predict_proba(X_val_scaled)[:, 1]
    best_threshold = 0.50
    best_val_f1 = 0.0

    for thresh in np.arange(0.30, 0.70, 0.02):
        val_preds = (val_probs >= thresh).astype(int)
        rec = recall_score(y_val, val_preds, zero_division=0)
        f1 = f1_score(y_val, val_preds, zero_division=0)
        if rec >= 0.94 and f1 > best_val_f1:
            best_val_f1 = f1
            best_threshold = float(thresh)

    print(f"      Tuned Decision Threshold on Validation set: {best_threshold:.2f} (Val F1={best_val_f1 * 100:.2f}%)")

    # Evaluate Champion on Held-Out Test Set (Unseen participants SA20-SA23 & SE13-SE15)
    test_probs = champion.predict_proba(X_test_scaled)[:, 1]
    test_preds = (test_probs >= best_threshold).astype(int)

    test_acc = accuracy_score(y_test, test_preds)
    test_prec = precision_score(y_test, test_preds, zero_division=0)
    test_rec = recall_score(y_test, test_preds, zero_division=0)
    test_f1 = f1_score(y_test, test_preds, zero_division=0)
    cm = confusion_matrix(y_test, test_preds)
    tn, fp, fn, tp = cm.ravel()

    # Calculate false alarm rate per hour on test ADL recordings (assuming 2.5s windows)
    adl_count = int(tn + fp)
    fpr = float(fp / adl_count) if adl_count > 0 else 0.0
    estimated_fah = round(fpr * (3600.0 / 2.5), 2)

    print("=" * 60)
    print("CHAMPION MODEL TEST RESULTS (HELD-OUT PARTICIPANTS SA20-SA23 & SE13-SE15):")
    print(f"  Accuracy:           {test_acc * 100:.2f}%")
    print(f"  Precision:          {test_prec * 100:.2f}%")
    print(f"  Recall:             {test_rec * 100:.2f}%")
    print(f"  F1-Score:           {test_f1 * 100:.2f}%")
    print(f"  Confusion Matrix:   TN={tn}, FP={fp}, FN={fn}, TP={tp}")
    print(f"  False Alarms:       {fp} of {adl_count} ADLs (FPR: {fpr * 100:.2f}%)")
    print(f"  Missed Falls:       {fn} of {tp + fn} Falls")
    print("=" * 60)

    # Feature Importance ranking
    importances = champion.feature_importances_
    feat_ranking = sorted(
        [{"name": name, "importance": round(float(imp), 4)} for name, imp in zip(FEATURE_NAMES, importances)],
        key=lambda x: x["importance"],
        reverse=True
    )
    print("Feature Importance Ranking:")
    for rank, f in enumerate(feat_ranking, 1):
        print(f"  {rank}. {f['name']:<22}: {f['importance'] * 100:.2f}%")

    # 5. Export Decision Trees and Scaler for on-device Dart Inference
    print("\n[5/5] Exporting on-device inference model and evaluation artifacts...")

    forest_serialized = []
    for tree in champion.estimators_:
        t = tree.tree_
        leaf_probs = [
            float(val[0][1] / (val[0][0] + val[0][1] + 1e-9))
            for val in t.value
        ]
        forest_serialized.append({
            "feature": t.feature.tolist(),
            "threshold": [round(float(v), 5) for v in t.threshold],
            "children_left": t.children_left.tolist(),
            "children_right": t.children_right.tolist(),
            "leaf_values": [round(v, 4) for v in leaf_probs]
        })

    model_metadata = {
        "model_name": "NOVA-FallNet",
        "model_version": "v1.2.0",
        "model_type": "RandomForestClassifier",
        "n_estimators": len(champion.estimators_),
        "decision_threshold": best_threshold,
        "feature_names": FEATURE_NAMES,
        "scaler": {
            "mean": [round(float(m), 5) for m in scaler.mean_],
            "scale": [round(float(s), 5) for s in scaler.scale_]
        },
        "trees": forest_serialized,
        "logistic_baseline": {
            "coefficients": [round(float(c), 5) for c in baseline.coef_[0]],
            "intercept": round(float(baseline.intercept_[0]), 5)
        }
    }

    os.makedirs("ml/models", exist_ok=True)
    os.makedirs("assets/ml", exist_ok=True)

    with open("ml/models/fall_detection_model.json", "w", encoding="utf-8") as f:
        json.dump(model_metadata, f, indent=2)

    with open("assets/ml/fall_detection_model.json", "w", encoding="utf-8") as f:
        json.dump(model_metadata, f, indent=2)

    # Generate Honest Evaluation Artifact for the Data Science Lab UI
    eval_artifact = {
        "experiment_title": "SisFall Calibrated Fall Detection Experiment",
        "model_version": "v1.2.0",
        "dataset_name": "SisFall Benchmark Suite (Universidad de Antioquia)",
        "provenance_details": provenance,
        "dataset_participants": 38,
        "training_subjects": len(TRAIN_SUBJECTS),
        "val_subjects": len(VAL_SUBJECTS),
        "test_subjects": len(TEST_SUBJECTS),
        "sample_counts": {
            "train": int(X_train.shape[0]),
            "val": int(X_val.shape[0]),
            "test": int(X_test.shape[0])
        },
        "metrics": {
            "accuracy": round(float(test_acc) * 100, 2),
            "precision": round(float(test_prec) * 100, 2),
            "recall": round(float(test_rec) * 100, 2),
            "f1_score": round(float(test_f1) * 100, 2),
            "decision_threshold": best_threshold,
            "false_alarm_rate_per_hour": estimated_fah
        },
        "confusion_matrix": {
            "true_negatives": int(tn),
            "false_positives": int(fp),
            "false_negatives": int(fn),
            "true_positives": int(tp)
        },
        "feature_importances": feat_ranking,
        "baseline_comparison": {
            "baseline_model": "Logistic Regression (L2)",
            "baseline_accuracy": round(float(base_acc) * 100, 2),
            "baseline_f1": round(float(base_f1) * 100, 2),
            "baseline_recall": round(float(base_rec) * 100, 2),
            "f1_improvement": round(float(test_f1 - base_f1) * 100, 2)
        },
        "test_examples": [
            {
                "label": "Forward Slip Fall (F01)",
                "true_class": "FALL",
                "features": {name: round(float(val), 2) for name, val in zip(FEATURE_NAMES, X_test[1])},
                "predicted_prob": round(float(test_probs[1]), 3)
            },
            {
                "label": "Normal Walking ADL (D01)",
                "true_class": "ADL",
                "features": {name: round(float(val), 2) for name, val in zip(FEATURE_NAMES, X_test[0])},
                "predicted_prob": round(float(test_probs[0]), 3)
            },
            {
                "label": "Sudden Stumble Recovery (D03)",
                "true_class": "ADL",
                "features": {name: round(float(val), 2) for name, val in zip(FEATURE_NAMES, X_test[2])},
                "predicted_prob": round(float(test_probs[2]), 3)
            }
        ]
    }

    with open("assets/ml/model_evaluation_artifact.json", "w", encoding="utf-8") as f:
        json.dump(eval_artifact, f, indent=2)

    print("Successfully exported:")
    print("  - ml/models/fall_detection_model.json")
    print("  - assets/ml/fall_detection_model.json")
    print("  - assets/ml/model_evaluation_artifact.json")
    print("=" * 60)


if __name__ == "__main__":
    train_and_export()
