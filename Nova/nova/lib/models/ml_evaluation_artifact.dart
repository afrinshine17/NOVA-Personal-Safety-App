import 'dart:convert';
import 'package:flutter/services.dart';

class MLEvaluationArtifact {
  final String experimentTitle;
  final String modelVersion;
  final String datasetName;
  final int datasetParticipants;
  final int trainingSubjects;
  final int valSubjects;
  final int testSubjects;
  final Map<String, int> sampleCounts;
  final Map<String, double> metrics;
  final Map<String, int> confusionMatrix;
  final List<Map<String, dynamic>> featureImportances;
  final Map<String, dynamic> baselineComparison;
  final List<Map<String, dynamic>> testExamples;

  const MLEvaluationArtifact({
    required this.experimentTitle,
    required this.modelVersion,
    required this.datasetName,
    required this.datasetParticipants,
    required this.trainingSubjects,
    required this.valSubjects,
    required this.testSubjects,
    required this.sampleCounts,
    required this.metrics,
    required this.confusionMatrix,
    required this.featureImportances,
    required this.baselineComparison,
    required this.testExamples,
  });

  factory MLEvaluationArtifact.fromJson(Map<String, dynamic> json) {
    return MLEvaluationArtifact(
      experimentTitle: json['experiment_title'] ?? 'ML Evaluation Experiment',
      modelVersion: json['model_version'] ?? 'v1.0.0',
      datasetName: json['dataset_name'] ?? 'SisFall Benchmark',
      datasetParticipants: json['dataset_participants'] ?? 38,
      trainingSubjects: json['training_subjects'] ?? 25,
      valSubjects: json['val_subjects'] ?? 6,
      testSubjects: json['test_subjects'] ?? 7,
      sampleCounts: Map<String, int>.from(json['sample_counts'] ?? {}),
      metrics: (json['metrics'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, (v as num).toDouble()),
          ) ??
          {},
      confusionMatrix: Map<String, int>.from(json['confusion_matrix'] ?? {}),
      featureImportances: (json['feature_importances'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [],
      baselineComparison:
          Map<String, dynamic>.from(json['baseline_comparison'] ?? {}),
      testExamples: (json['test_examples'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [],
    );
  }

  static Future<MLEvaluationArtifact?> loadFromBundle() async {
    try {
      final jsonStr = await rootBundle
          .loadString('assets/ml/model_evaluation_artifact.json');
      final Map<String, dynamic> data = json.decode(jsonStr);
      return MLEvaluationArtifact.fromJson(data);
    } catch (_) {
      return null;
    }
  }
}
