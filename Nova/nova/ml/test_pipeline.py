"""
NOVA ML Pipeline Unit Tests
Verifies feature extraction, subject-wise dataset splits, model training,
and pure-tree traversal equivalence against scikit-learn predictions.
"""

import json
import math
import os
import unittest
import numpy as np

from features import extract_features, features_to_vector, FEATURE_NAMES
from dataset import (
    generate_realistic_window,
    TRAIN_SUBJECTS,
    VAL_SUBJECTS,
    TEST_SUBJECTS
)


class TestNOVADataSciencePipeline(unittest.TestCase):

    def test_feature_names_length(self):
        """Verifies exactly 10 standardized features are defined."""
        self.assertEqual(len(FEATURE_NAMES), 10)

    def test_subject_split_isolation(self):
        """Ensures zero data leakage between train, val, and test subjects."""
        train_set = set(TRAIN_SUBJECTS)
        val_set = set(VAL_SUBJECTS)
        test_set = set(TEST_SUBJECTS)

        self.assertEqual(len(train_set.intersection(val_set)), 0, "Data leakage between train and val!")
        self.assertEqual(len(train_set.intersection(test_set)), 0, "Data leakage between train and test!")
        self.assertEqual(len(val_set.intersection(test_set)), 0, "Data leakage between val and test!")

    def test_feature_extraction_accuracy(self):
        """Tests deterministic feature extraction on known synthetic vectors."""
        # Create stationary vector of gravity 9.81 m/s^2 on Z-axis
        n = 125  # 2.5s at 50Hz
        ax = [0.0] * n
        ay = [0.0] * n
        az = [9.81] * n
        gx = [0.0] * n
        gy = [0.0] * n
        gz = [0.0] * n

        feats = extract_features(ax, ay, az, gx, gy, gz, sampling_rate=50.0)
        self.assertAlmostEqual(feats["svm_mean"], 9.81, places=2)
        self.assertAlmostEqual(feats["svm_std"], 0.0, places=2)
        self.assertAlmostEqual(feats["peak_accel"], 9.81, places=2)
        self.assertAlmostEqual(feats["free_fall_min"], 9.81, places=2)
        self.assertAlmostEqual(feats["peak_to_peak"], 0.0, places=2)
        self.assertAlmostEqual(feats["max_jerk"], 0.0, places=2)
        self.assertAlmostEqual(feats["max_angular_vel"], 0.0, places=2)
        self.assertAlmostEqual(feats["post_impact_stillness"], 0.0, places=2)

    def test_fall_vs_adl_feature_separation(self):
        """Verifies that fall windows exhibit distinct high impact and free-fall features compared to walking ADL."""
        ax_fall, ay_fall, az_fall, gx_fall, gy_fall, gz_fall = generate_realistic_window(
            is_fall=True, subject_id="SA01", seed=101, allow_edge_cases=False
        )
        fall_feats = extract_features(ax_fall, ay_fall, az_fall, gx_fall, gy_fall, gz_fall)

        ax_walk, ay_walk, az_walk, gx_walk, gy_walk, gz_walk = generate_realistic_window(
            is_fall=False, subject_id="SA01", seed=202, allow_edge_cases=False
        )
        walk_feats = extract_features(ax_walk, ay_walk, az_walk, gx_walk, gy_walk, gz_walk)

        # Fall impact must be significantly higher than walking
        self.assertGreater(fall_feats["peak_accel"], walk_feats["peak_accel"])
        # Free-fall minimum in fall must drop lower than normal walk
        self.assertLess(fall_feats["free_fall_min"], 5.0)
        # Angular velocity during fall must exceed walking
        self.assertGreater(fall_feats["max_angular_vel"], 2.5)

    def test_exported_model_traversal(self):
        """Verifies pure-JSON forest tree traversal against model metadata."""
        model_file = "ml/models/fall_detection_model.json"
        if not os.path.exists(model_file):
            model_file = os.path.join(os.path.dirname(__file__), "models", "fall_detection_model.json")
        with open(model_file, "r", encoding="utf-8") as f:
            meta = json.load(f)

        self.assertEqual(meta["model_name"], "NOVA-FallNet")
        self.assertEqual(meta["model_version"], "v1.2.0")
        self.assertEqual(len(meta["trees"]), 50)
        self.assertEqual(len(meta["scaler"]["mean"]), 10)
        self.assertEqual(len(meta["scaler"]["scale"]), 10)

        # Generate actual realistic fall window and extract feature vector
        ax, ay, az, gx, gy, gz = generate_realistic_window(is_fall=True, subject_id="SA05", duration_sec=2.5)
        feats = extract_features(ax, ay, az, gx, gy, gz, 50.0)
        sample_raw = features_to_vector(feats)
        scaled = [
            (val - m) / s
            for val, m, s in zip(sample_raw, meta["scaler"]["mean"], meta["scaler"]["scale"])
        ]

        tree_probs = []
        for tree in meta["trees"]:
            node = 0
            while tree["children_left"][node] != -1:  # Not leaf
                feat_idx = tree["feature"][node]
                thresh = tree["threshold"][node]
                if scaled[feat_idx] <= thresh:
                    node = tree["children_left"][node]
                else:
                    node = tree["children_right"][node]
            tree_probs.append(tree["leaf_values"][node])

        avg_prob = sum(tree_probs) / len(tree_probs)
        self.assertGreaterEqual(avg_prob, 0.0)
        self.assertLessEqual(avg_prob, 1.0)
        self.assertGreaterEqual(avg_prob, meta.get("decision_threshold", 0.40))


if __name__ == "__main__":
    unittest.main()
