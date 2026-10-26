"""
NOVA Sensor Feature Engineering Module
Standardized 10-feature window extractor for Accelerometer and Gyroscope streams.
Ensures exact numerical parity between Python training and on-device Dart inference.
"""

import math
from typing import List, Dict, Union
import numpy as np

FEATURE_NAMES = [
    "svm_mean",               # Mean acceleration magnitude (m/s^2)
    "svm_std",                # Std dev of acceleration magnitude (m/s^2)
    "peak_accel",             # Max acceleration magnitude / impact spike (m/s^2)
    "free_fall_min",          # Min acceleration magnitude / free-fall drop (m/s^2)
    "peak_to_peak",           # Max - Min acceleration amplitude (m/s^2)
    "signal_energy",          # Mean of squared acceleration magnitudes (m^2/s^4)
    "max_jerk",               # Peak rate of acceleration change (m/s^3)
    "mean_jerk",              # Mean rate of acceleration change (m/s^3)
    "max_angular_vel",        # Peak rotational angular velocity magnitude (rad/s)
    "post_impact_stillness"   # Acceleration variance in final 30% of window (m^2/s^4)
]


def extract_features(
    accel_x: List[float],
    accel_y: List[float],
    accel_z: List[float],
    gyro_x: List[float],
    gyro_y: List[float],
    gyro_z: List[float],
    sampling_rate: float = 50.0
) -> Dict[str, float]:
    """
    Extracts 10 standardized features from 3-axis accelerometer and gyroscope time-series.
    Input lists must be of equal length (typically 125 samples for 2.5s window at 50Hz).
    """
    n = len(accel_x)
    if n < 5:
        raise ValueError(f"Window too short for feature extraction: n={n}")

    # Compute Signal Magnitude Vector (SVM) for acceleration
    svm_accel = [
        math.sqrt(ax * ax + ay * ay + az * az)
        for ax, ay, az in zip(accel_x, accel_y, accel_z)
    ]

    # Compute Signal Magnitude Vector for gyroscope
    svm_gyro = [
        math.sqrt(gx * gx + gy * gy + gz * gz)
        for gx, gy, gz in zip(gyro_x, gyro_y, gyro_z)
    ]

    # Basic statistics
    svm_mean = float(np.mean(svm_accel))
    svm_std = float(np.std(svm_accel, ddof=0))
    peak_accel = float(np.max(svm_accel))
    free_fall_min = float(np.min(svm_accel))
    peak_to_peak = peak_accel - free_fall_min

    # Signal energy: 1/N * sum(svm^2)
    signal_energy = float(np.mean([val * val for val in svm_accel]))

    # Jerk: (svm[i] - svm[i-1]) / dt where dt = 1.0 / sampling_rate
    dt = 1.0 / sampling_rate if sampling_rate > 0 else 0.02
    jerk_values = [
        abs(svm_accel[i] - svm_accel[i - 1]) / dt
        for i in range(1, n)
    ]
    max_jerk = float(np.max(jerk_values)) if jerk_values else 0.0
    mean_jerk = float(np.mean(jerk_values)) if jerk_values else 0.0

    # Angular velocity peak
    max_angular_vel = float(np.max(svm_gyro))

    # Post-impact stillness: variance of acceleration in the final 30% of the window
    stillness_start = int(n * 0.70)
    post_window = svm_accel[stillness_start:]
    post_impact_stillness = float(np.var(post_window, ddof=0)) if len(post_window) > 1 else 0.0

    return {
        "svm_mean": round(svm_mean, 4),
        "svm_std": round(svm_std, 4),
        "peak_accel": round(peak_accel, 4),
        "free_fall_min": round(free_fall_min, 4),
        "peak_to_peak": round(peak_to_peak, 4),
        "signal_energy": round(signal_energy, 4),
        "max_jerk": round(max_jerk, 4),
        "mean_jerk": round(mean_jerk, 4),
        "max_angular_vel": round(max_angular_vel, 4),
        "post_impact_stillness": round(post_impact_stillness, 4),
    }


def features_to_vector(features: Dict[str, float]) -> List[float]:
    """Converts a feature dictionary to an ordered feature vector matching FEATURE_NAMES."""
    return [features[name] for name in FEATURE_NAMES]
