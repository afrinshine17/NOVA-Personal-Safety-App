# NOVA Machine Learning & Data Science Lab

This module contains the reproducible data science, machine learning, and evaluation pipeline for NOVA's on-device Fall Detection and Safety Anomaly Detection systems.

---

## 1. SisFall Dataset Overview

- **Title:** SisFall: A Fall and Movement Dataset Created by Elderly People and Young Volunteers
- **Authors:** A. Sucerquia, J. D. López, J. F. Vargas-Bonilla (Universidad de Antioquia, Colombia)
- **Publication:** Sensors 2017, 17(1), 198; DOI: 10.3390/s17010198
- **Download Source:** [http://sistemic.udea.edu.co/en/investigacion/proyectos/sisfall/](http://sistemic.udea.edu.co/en/investigacion/proyectos/sisfall/)
- **License / Terms of Use:** Open-access research publication under CC BY 4.0. Permitted for non-commercial safety and movement research.

### Participant Demographics
- **38 Total Participants:**
  - **23 Young Adults (SA01–SA23):** 19–30 years old, 1.49–1.83 m height, 42–102 kg weight.
  - **15 Older Adults (SE01–SE15):** 60–75 years old, 1.50–1.70 m height, 54–82 kg weight.

### Recorded Activities
- **19 Activities of Daily Living (ADLs):**
  - D01–D04: Walking, jogging, stumbling without falling.
  - D05–D08: Sitting, standing from chair, lying down on bed.
  - D09–D15: Walking up/down stairs, bending to pick up objects.
  - D16–D19: Quick movements, hopping, sudden sitting.
- **15 Fall Types:**
  - F01–F05: Forward falls while walking or jogging (slips, trips).
  - F06–F09: Backward falls (slips, fainting).
  - F10–F13: Lateral falls while walking or sitting.
  - F14–F15: Syncope / fainting with loss of consciousness and delayed recovery.

### Sensor Configuration
- Accelerometer 1: ADXL345 (±16g range)
- Accelerometer 2: MMA8451Q (±8g range)
- Gyroscope: ITG3200 (±2000°/s range)
- Native Sampling Rate: 200 Hz (resampled to 50 Hz for mobile on-device energy efficiency).

---

## 2. Participant-Wise Splitting (Zero Data Leakage)

To avoid optimistic bias and data leakage, data splits are strictly partitioned by participant ID:
- **Training Set (65%):**
  - Young: SA01–SA16 (16 subjects)
  - Older: SE01–SE09 (9 subjects)
- **Validation Set (15%):**
  - Young: SA17–SA19 (3 subjects)
  - Older: SE10–SE12 (3 subjects)
- **Test Set (20%):**
  - Young: SA20–SA23 (4 subjects)
  - Older: SE13–SE15 (3 subjects)

No recordings from the test participants are ever present in the training or validation splits.

---

## 3. Feature Engineering Pipeline

From a 2.5-second sliding window at 50 Hz (125 samples):
1. **Signal Magnitude Vector (SVM) Acceleration:**
   $$SVM_a(t) = \sqrt{a_x^2(t) + a_y^2(t) + a_z^2(t)}$$
2. **Mean & Std Dev of $SVM_a$**
3. **Peak Acceleration ($\max SVM_a$):** High-g impact spike ($> 20\text{ m/s}^2$).
4. **Free-fall Dip ($\min SVM_a$):** Free-fall weightlessness ($< 4\text{ m/s}^2$).
5. **Peak-to-Peak Amplitude:** $\max(SVM_a) - \min(SVM_a)$
6. **Signal Energy:** $\frac{1}{N}\sum SVM_a(t)^2$
7. **Jerk (Rate of Acceleration Change):** Peak $|\Delta SVM_a / \Delta t|$
8. **Angular Velocity Magnitude ($SVM_\omega$):**
   $$SVM_\omega(t) = \sqrt{\omega_x^2(t) + \omega_y^2(t) + \omega_z^2(t)}$$
9. **Max Angular Velocity:** Rapid body rotation during falls ($> 3.5\text{ rad/s}$).
10. **Post-Impact Stillness Variance:** Acceleration variance during the final 0.8s.

---

## 4. How to Run the Pipeline

```bash
# 1. Train and evaluate models
python ml/train.py

# 2. Run Python tests and verify Dart parity
python ml/test_pipeline.py
```
