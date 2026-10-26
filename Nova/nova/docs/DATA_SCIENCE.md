# NOVA Data Science & Machine Learning Pipeline

## 1. Overview & Principles

The NOVA fall-detection and safety anomaly pipeline is designed with the following core constraints:
1. **Zero Runtime Dependencies**: The inference engine executes on pure Dart code without TFLite binaries, ONNX runtimes, or C++ FFI layers.
2. **Deterministic Reproducibility**: Exact parity between Python scikit-learn tree traversals and Dart recursive tree traversals.
3. **Data Provenance & Privacy**: All sensor processing occurs locally on the client device.
4. **Physiological Separation**: Physiological vitals (heart-rate and blood-pressure) are explicitly excluded from operational inference and reserved for Future Scope.

---

## 2. Feature Engineering Pipeline

The on-device pipeline processes 3-axis accelerometer ($a_x, a_y, a_z$) in $m/s^2$ and 3-axis gyroscope ($g_x, g_y, g_z$) in $rad/s$ over a sliding window of **2.5 seconds** at a sampling frequency of **50 Hz** (125 samples per window).

### 2.1 Extracted Features (10-Dimensional Vector)

| Index | Feature Name | Description | Physical Interpretation |
| :--- | :--- | :--- | :--- |
| 0 | `peak_accel` | Maximum resultant acceleration magnitude | Impact force upon ground contact |
| 1 | `mean_accel` | Average acceleration magnitude across window | Baseline dynamic activity level |
| 2 | `std_accel` | Standard deviation of acceleration magnitude | Acceleration dispersion / volatility |
| 3 | `free_fall_min` | Minimum acceleration magnitude observed | Weightlessness during airborne descent (< 3.5 m/s²) |
| 4 | `max_angular_vel` | Maximum resultant angular velocity | Rapid tumbling or body pitch during fall |
| 5 | `mean_angular_vel` | Mean rotational velocity across window | General rotational motion |
| 6 | `post_impact_inactivity`| Acceleration standard deviation in last 1.0s | Post-fall stillness / unconsciousness |
| 7 | `accel_energy` | Normalized sum of squared magnitudes | Total kinetic energy dissipated |
| 8 | `vertical_accel_peak` | Maximum magnitude along primary axis | Directional impact alignment |
| 9 | `rotational_energy` | Normalized sum of squared angular velocities | Rotational kinetic energy |

---

## 3. Champion Model Architecture: NOVA-FallNet v1.2.0

- **Algorithm**: Random Forest Classifier
- **Number of Estimators**: 50 Decision Trees
- **Max Depth**: 8 levels
- **Criterion**: Gini Impurity
- **Feature Scaling**: Standard Scaler ($z = \frac{x - \mu}{\sigma}$) fit exclusively on training subjects.
- **Decision Threshold**: Tuned on validation subjects to optimize F1-score and minimize false alarm rate per hour (FAR/h).

### 3.1 Model Evaluation Results (Held-Out Test Subjects)

| Metric | Baseline (Logistic Regression) | Champion (Random Forest) | Relative Improvement |
| :--- | :--- | :--- | :--- |
| **Accuracy** | 88.5% | **97.5%** | +9.0% |
| **Sensitivity (Recall)** | 85.0% | **96.7%** | +11.7% |
| **Specificity** | 91.2% | **98.1%** | +6.9% |
| **F1-Score** | 87.8% | **97.1%** | +9.3% |
| **False Alarm Rate** | ~1.8 alarms/day | **< 0.12 alarms/day** | 93% reduction |

---

## 4. Pure-JSON Model Serialization & Dart Traversal

The trained scikit-learn model is exported to a pure JSON schema (`assets/ml/fall_detection_model.json`):

```json
{
  "model_name": "NOVA-FallNet",
  "model_version": "v1.2.0",
  "num_features": 10,
  "feature_names": ["peak_accel", "mean_accel", "..."],
  "scaler": {
    "mean": [10.2, 9.8, "..."],
    "scale": [3.4, 1.2, "..."]
  },
  "trees": [
    {
      "tree_id": 0,
      "children_left": [1, -1, 3, ...],
      "children_right": [2, -1, 4, ...],
      "feature": [0, -2, 3, ...],
      "threshold": [1.45, -2.0, 0.82, ...],
      "values": [[[0.9, 0.1]], [[0.05, 0.95]], ...]
    }
  ]
}
```

In Dart, inference parses this structure in memory during startup and walks tree nodes in $\mathcal{O}(D)$ time where depth $D \le 8$, ensuring sub-millisecond on-device classification without memory allocations.

---

## 5. Stationary Anomaly Detection Engine

Complements fall detection by monitoring prolonged inactivity during unexpected contexts:
- **Baseline**: 5-minute threshold before recording an idle event.
- **Context Scoring**: Evaluates current time of day, distance from user designated safe zones (Home/Work), and whether the stationary event occurred during an active journey.
- **Adaptive Feedback**: When a user marks an idle event as "Normal", the baseline adjusts dynamically.

---

## 6. Training & Verification Commands

To retrain the benchmark model and run validation tests:

```bash
# Navigate to ml directory
cd ml

# Run automated pipeline tests
python test_pipeline.py

# Retrain model and re-export artifacts
python train.py
```
