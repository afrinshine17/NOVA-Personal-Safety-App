import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/safety_provider.dart';
import '../../models/telemetry_model.dart';
import '../../models/ml_evaluation_artifact.dart';
import '../../services/firestore_service.dart';
import '../../services/sensor_feature_extractor.dart';

class AIMonitoringScreen extends StatefulWidget {
  const AIMonitoringScreen({super.key});

  @override
  State<AIMonitoringScreen> createState() => _AIMonitoringScreenState();
}

class _AIMonitoringScreenState extends State<AIMonitoringScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  StreamSubscription<List<String>>? _consoleSubscription;
  List<String> _consoleLogs = [];
  bool _isShowingFallDialog = false;

  MLEvaluationArtifact? _evaluationArtifact;
  bool _isLoadingArtifact = true;

  // Selected synthetic test window for interactive exploration
  String _activeTestLabel = 'Live Sensor Window';
  SensorWindowFeatures? _activeFeatures;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 2, vsync: this);

    _loadEvaluationArtifact();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final safety = Provider.of<SafetyProvider>(context, listen: false);
      safety.initMLModel();
      _consoleLogs = safety.telemetryService.consoleLogs;
      _consoleSubscription =
          safety.telemetryService.consoleLogsStream.listen((logs) {
        if (mounted) {
          setState(() {
            _consoleLogs = logs;
          });
        }
      });

      // Hook automatic anomaly detection
      safety.telemetryService.onAnomalyDetected = (TelemetryModel t) {
        if (safety.emergencyTriggerEnabled &&
            !_isShowingFallDialog &&
            mounted) {
          _showFallWarningDialog(t, isTest: false);
        }
      };
    });
  }

  Future<void> _loadEvaluationArtifact() async {
    final artifact = await MLEvaluationArtifact.loadFromBundle();
    if (mounted) {
      setState(() {
        _evaluationArtifact = artifact;
        _isLoadingArtifact = false;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _consoleSubscription?.cancel();
    super.dispose();
  }

  /// Triggers the manual test fall anomaly required by Section 12.2
  void _triggerTestFallAnomaly() {
    if (_isShowingFallDialog) return;
    final safety = Provider.of<SafetyProvider>(context, listen: false);
    final testTelemetry =
        safety.telemetryService.generateTick(forceAnomaly: true);
    safety.telemetryService.addConsoleLog(
        '>>> MANUAL TEST: Simulated Fall Anomaly Event Triggered');
    safety.fallDetectionService
        .triggerSimulatedFallTest(userId: safety.currentUserId ?? 'user');
    _showFallWarningDialog(testTelemetry, isTest: true);
  }

  void _showFallWarningDialog(TelemetryModel telemetry,
      {required bool isTest}) {
    if (_isShowingFallDialog) return;
    _isShowingFallDialog = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dContext) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: Colors.red, size: 28),
              const SizedBox(width: 8),
              Text(
                isTest ? 'Test Fall Anomaly' : 'Fall Detection Anomaly',
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isTest
                    ? 'This is a simulated fall anomaly test for evaluation purposes. No emergency services are contacted.'
                    : 'Simulated high-impact fall anomaly pattern detected by the sensor simulation telemetry engine.',
                style:
                    const TextStyle(fontWeight: FontWeight.w500, height: 1.3),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.speed, color: Colors.red, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Simulated Impact Confidence: ${(telemetry.fallConfidence * 100).toStringAsFixed(1)}%',
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Note: Sensor readings are synthetic demonstrations and not clinical medical diagnoses.',
                style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                    fontStyle: FontStyle.italic),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dContext);
                _isShowingFallDialog = false;
                final safety =
                    Provider.of<SafetyProvider>(context, listen: false);
                safety.telemetryService.addConsoleLog(
                    'Fall dialog cancelled: User confirmed safety');
              },
              child: const Text('Cancel (Safe)'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dContext);
                _isShowingFallDialog = false;

                final safety =
                    Provider.of<SafetyProvider>(context, listen: false);
                final success = await safety.triggerSOS(
                    type: isTest ? 'FALL_TEST' : 'FALL_DETECTION');

                // Log fall anomaly to timeline
                final firestore = FirestoreService();
                await firestore.addActivityLog(
                  userId: 'mock_uid_123',
                  action: isTest ? 'Fall Anomaly Test' : 'Fall-anomaly alert',
                  details:
                      'Simulated impact ${(telemetry.fallConfidence * 100).toStringAsFixed(1)}% verified by user',
                );

                safety.telemetryService.addConsoleLog(
                    'Fall anomaly confirmed: Demo emergency workflow triggered');

                if (mounted && success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'Simulated Fall SOS incident recorded. Status set to ALERTING.'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Confirm & Record SOS',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    ).then((_) {
      _isShowingFallDialog = false;
    });
  }

  Widget _buildDiagnosticCard({
    required String title,
    required String status,
    required double confidence,
    required IconData icon,
    required Color color,
    required String subtitle,
    required BuildContext context,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final isNormal =
        status.toLowerCase() == 'safe' || status.toLowerCase() == 'normal';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 10,
                          color: isDark
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: (isNormal ? Colors.green : Colors.red)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      color: isNormal ? Colors.green : Colors.red,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Diagnostic Confidence',
                  style: TextStyle(
                      fontSize: 11,
                      color:
                          isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                ),
                Text(
                  '${(confidence * 100).toStringAsFixed(1)}%',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 12, color: color),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: confidence),
                duration: const Duration(milliseconds: 600),
                builder: (context, value, child) {
                  return LinearProgressIndicator(
                    value: value,
                    backgroundColor:
                        isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                    color: color,
                    minHeight: 5,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------------------
  // DATA SCIENCE LAB BUILDER
  // --------------------------------------------------------------------------
  Widget _buildDataScienceLab(BuildContext context, SafetyProvider safety) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final prediction = safety.latestMlPrediction;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner: Active Model Version & Status
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                    : [Colors.blue.shade50, Colors.indigo.shade50],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark
                    ? Colors.blue.withValues(alpha: 0.3)
                    : Colors.blue.shade200,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child:
                      const Icon(Icons.science, color: Colors.blue, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            safety.mlFallService.modelName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.blue.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              safety.mlFallService.modelVersion,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'On-Device Random Forest Ensemble (50 Trees) • SisFall Calibrated',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'ONLINE',
                    style: TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.w900,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Section 1: Live Model Inference Card
          Text(
            'LIVE MODEL INFERENCE',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Active Classification',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _activeTestLabel,
                            style: TextStyle(
                              fontSize: 10,
                              color: isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: (prediction?.isSuspectedFall == true)
                              ? Colors.red.withValues(alpha: 0.15)
                              : Colors.green.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          (prediction?.isSuspectedFall == true)
                              ? 'SUSPECTED FALL'
                              : 'NORMAL ACTIVITY',
                          style: TextStyle(
                            color: (prediction?.isSuspectedFall == true)
                                ? Colors.red
                                : Colors.green,
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Fall Probability P(Fall)',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                        ),
                      ),
                      Text(
                        '${((prediction?.confidence ?? 0.0) * 100).toStringAsFixed(1)}% (Threshold: ${(safety.mlFallService.decisionThreshold * 100).toStringAsFixed(0)}%)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: (prediction?.isSuspectedFall == true)
                              ? Colors.red
                              : Colors.blue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: prediction?.confidence ?? 0.0,
                      minHeight: 8,
                      backgroundColor:
                          isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                      color: (prediction?.isSuspectedFall == true)
                          ? Colors.red
                          : Colors.blue,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Top Contributing Attribution Indicators
                  if (prediction?.featureAttributions.isNotEmpty == true) ...[
                    const Text(
                      'Top Extracted Window Indicators:',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children:
                          prediction!.featureAttributions.entries.map((e) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.grey.shade800
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isDark
                                  ? Colors.grey.shade700
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Text(
                            '${e.key}: ${e.value.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  if ((_activeFeatures ?? safety.latestWindowFeatures) !=
                      null) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Recent Sensor-Window Features (10-D Vector):',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'SVM Mean: ${(_activeFeatures ?? safety.latestWindowFeatures)!.svmMean} m/s² • Peak: ${(_activeFeatures ?? safety.latestWindowFeatures)!.peakAccel} m/s² • Free-Fall: ${(_activeFeatures ?? safety.latestWindowFeatures)!.freeFallMin} m/s² • Max Jerk: ${(_activeFeatures ?? safety.latestWindowFeatures)!.maxJerk} m/s³ • Max Rot: ${(_activeFeatures ?? safety.latestWindowFeatures)!.maxAngularVel} rad/s • Stillness: ${(_activeFeatures ?? safety.latestWindowFeatures)!.postImpactStillness}',
                      style: TextStyle(
                        fontSize: 10,
                        color: isDark
                            ? Colors.grey.shade400
                            : Colors.grey.shade600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Interactive Test Buttons
                  const Text(
                    'Interactive Test Scenarios (Labeled Benchmarks):',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            // Forward Slip Fall test features
                            const fallFeats = SensorWindowFeatures(
                              svmMean: 10.4,
                              svmStd: 6.8,
                              peakAccel: 32.5,
                              freeFallMin: 2.1,
                              peakToPeak: 30.4,
                              signalEnergy: 160.0,
                              maxJerk: 210.0,
                              meanJerk: 35.0,
                              maxAngularVel: 6.2,
                              postImpactStillness: 0.04,
                            );
                            setState(() {
                              _activeTestLabel = 'Synthetic Slip Fall (F01)';
                              _activeFeatures = fallFeats;
                            });
                            safety.runMLInference(
                              customFeatures: fallFeats,
                              isSimulated: true,
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          child: const Text('Test Fall (Slip)',
                              style: TextStyle(fontSize: 11)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            // Walking ADL test features
                            const walkFeats = SensorWindowFeatures(
                              svmMean: 9.85,
                              svmStd: 1.2,
                              peakAccel: 13.8,
                              freeFallMin: 7.2,
                              peakToPeak: 6.6,
                              signalEnergy: 98.5,
                              maxJerk: 55.0,
                              meanJerk: 14.0,
                              maxAngularVel: 1.4,
                              postImpactStillness: 0.22,
                            );
                            setState(() {
                              _activeTestLabel = 'Synthetic Walking ADL (D01)';
                              _activeFeatures = walkFeats;
                            });
                            safety.runMLInference(
                              customFeatures: walkFeats,
                              isSimulated: true,
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.green,
                            side: const BorderSide(color: Colors.green),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          child: const Text('Test Walk (ADL)',
                              style: TextStyle(fontSize: 11)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            // Sudden Stumble test features
                            const stumbleFeats = SensorWindowFeatures(
                              svmMean: 10.1,
                              svmStd: 3.2,
                              peakAccel: 18.5,
                              freeFallMin: 5.8,
                              peakToPeak: 12.7,
                              signalEnergy: 112.0,
                              maxJerk: 110.0,
                              meanJerk: 22.0,
                              maxAngularVel: 2.5,
                              postImpactStillness: 0.35,
                            );
                            setState(() {
                              _activeTestLabel = 'Synthetic Stumble (D03)';
                              _activeFeatures = stumbleFeats;
                            });
                            safety.runMLInference(
                              customFeatures: stumbleFeats,
                              isSimulated: true,
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.orange,
                            side: const BorderSide(color: Colors.orange),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          child: const Text('Test Stumble',
                              style: TextStyle(fontSize: 11)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Section 2: Real Dataset & Experiment Evaluation Artifacts
          Text(
            'EXPERIMENT & EVALUATION ARTIFACTS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          if (_isLoadingArtifact)
            const Center(child: CircularProgressIndicator())
          else if (_evaluationArtifact != null) ...[
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _evaluationArtifact!.datasetName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          '${_evaluationArtifact!.datasetParticipants} Participants (Subject-wise split)',
                          style: TextStyle(
                            fontSize: 10,
                            color: isDark
                                ? Colors.grey.shade400
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Metrics Grid (Accuracy, Precision, Recall, F1)
                    Row(
                      children: [
                        _buildMetricChip(
                          'Accuracy',
                          '${_evaluationArtifact!.metrics['accuracy']?.toStringAsFixed(1)}%',
                          Colors.blue,
                          isDark,
                        ),
                        const SizedBox(width: 8),
                        _buildMetricChip(
                          'Precision',
                          '${_evaluationArtifact!.metrics['precision']?.toStringAsFixed(1)}%',
                          Colors.purple,
                          isDark,
                        ),
                        const SizedBox(width: 8),
                        _buildMetricChip(
                          'Recall',
                          '${_evaluationArtifact!.metrics['recall']?.toStringAsFixed(1)}%',
                          Colors.green,
                          isDark,
                        ),
                        const SizedBox(width: 8),
                        _buildMetricChip(
                          'F1-Score',
                          '${_evaluationArtifact!.metrics['f1_score']?.toStringAsFixed(1)}%',
                          Colors.orange,
                          isDark,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Confusion Matrix Table
                    const Text(
                      'Held-Out Test Set Confusion Matrix (Subjects SA20-SA23 & SE13-SE15):',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Table(
                      border: TableBorder.all(
                        color: isDark
                            ? Colors.grey.shade700
                            : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      children: [
                        TableRow(
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.grey.shade800
                                : Colors.grey.shade100,
                          ),
                          children: const [
                            Padding(
                              padding: EdgeInsets.all(8.0),
                              child: Text('Actual \\ Predicted',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 10)),
                            ),
                            Padding(
                              padding: EdgeInsets.all(8.0),
                              child: Text('Pred: ADL',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 10)),
                            ),
                            Padding(
                              padding: EdgeInsets.all(8.0),
                              child: Text('Pred: Fall',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 10)),
                            ),
                          ],
                        ),
                        TableRow(
                          children: [
                            const Padding(
                              padding: EdgeInsets.all(8.0),
                              child: Text('Actual ADL',
                                  style: TextStyle(fontSize: 10)),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Text(
                                'TN: ${_evaluationArtifact!.confusionMatrix['true_negatives']}',
                                style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Text(
                                'FP: ${_evaluationArtifact!.confusionMatrix['false_positives']}',
                                style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red),
                              ),
                            ),
                          ],
                        ),
                        TableRow(
                          children: [
                            const Padding(
                              padding: EdgeInsets.all(8.0),
                              child: Text('Actual Fall',
                                  style: TextStyle(fontSize: 10)),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Text(
                                'FN: ${_evaluationArtifact!.confusionMatrix['false_negatives']}',
                                style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Text(
                                'TP: ${_evaluationArtifact!.confusionMatrix['true_positives']}',
                                style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Feature Importance Breakdown
                    const Text(
                      'Feature Importances (Random Forest):',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    ..._evaluationArtifact!.featureImportances.take(5).map((f) {
                      final imp = (f['importance'] as num).toDouble();
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3.0),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 140,
                              child: Text(
                                f['name'].toString(),
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: imp,
                                  minHeight: 6,
                                  backgroundColor: isDark
                                      ? Colors.grey.shade800
                                      : Colors.grey.shade200,
                                  color: Colors.indigo,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${(imp * 100).toStringAsFixed(1)}%',
                              style: const TextStyle(
                                  fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ] else
            const Text('Model not trained or evaluation artifact missing.'),

          const SizedBox(height: 16),

          // Section 3: Stationary Location Anomaly Explorer
          Text(
            'STATIONARY LOCATION DATA SCIENCE',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Personal Stationary Baseline',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${safety.stationaryAnomalyModel.userProfile.totalObservedSessions} SESSIONS LEARNED',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Learned Mean Duration: ${safety.stationaryAnomalyModel.userProfile.meanDurationMinutes.toStringAsFixed(1)} min • Std: ±${safety.stationaryAnomalyModel.userProfile.stdDurationMinutes.toStringAsFixed(1)} min',
                    style: TextStyle(
                      fontSize: 11,
                      color:
                          isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      safety.markStationaryAsNormal(
                        durationMinutes: 25.0,
                        hourOfDay: DateTime.now().hour,
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Stationary duration updated to personal normal baseline.'),
                          backgroundColor: Colors.blue,
                        ),
                      );
                    },
                    icon: const Icon(Icons.check_circle_outline, size: 16),
                    label: const Text('Mark Current Stop as Normal Activity',
                        style: TextStyle(fontSize: 11)),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Section 4: Recent Prediction History
          Text(
            'RECENT PREDICTION HISTORY',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          if (safety.predictionHistory.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Text(
                'No predictions recorded yet. Run a live window or test scenario above.',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: safety.predictionHistory.take(5).length,
              itemBuilder: (context, idx) {
                final item = safety.predictionHistory[idx];
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    dense: true,
                    leading: Icon(
                      item.isSuspectedFall
                          ? Icons.warning_rounded
                          : Icons.check_circle,
                      color: item.isSuspectedFall ? Colors.red : Colors.green,
                      size: 22,
                    ),
                    title: Text(
                      item.isSuspectedFall
                          ? 'Suspected Fall Event'
                          : 'Normal Activity',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    subtitle: Text(
                      'P(Fall): ${(item.confidence * 100).toStringAsFixed(1)}% • ${item.timestamp.hour.toString().padLeft(2, '0')}:${item.timestamp.minute.toString().padLeft(2, '0')}:${item.timestamp.second.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontSize: 10),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: item.isSimulated
                            ? Colors.orange.withValues(alpha: 0.15)
                            : Colors.blue.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.isSimulated ? 'SYNTHETIC' : 'REAL SENSOR',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: item.isSimulated ? Colors.orange : Colors.blue,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildMetricChip(
      String label, String value, Color color, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final safetyProvider = Provider.of<SafetyProvider>(context);
    final telemetry = safetyProvider.telemetry;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Monitoring & Data Science',
            style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        bottom: TabBar(
          controller: _tabController,
          labelColor: theme.colorScheme.primary,
          unselectedLabelColor:
              isDark ? Colors.grey.shade400 : Colors.grey.shade600,
          indicatorColor: theme.colorScheme.primary,
          indicatorWeight: 3,
          tabs: const [
            Tab(text: 'Live Diagnostics', icon: Icon(Icons.sensors, size: 20)),
            Tab(
                text: 'Data Science Lab',
                icon: Icon(Icons.analytics, size: 20)),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            // Tab 1: Live Diagnostics (Sections 12.1 - 12.6)
            Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20.0, vertical: 10.0),
                    child: Column(
                      children: [
                        // 12.1 Fall Detection Scanner
                        _buildDiagnosticCard(
                          title: 'Fall Detection Scanner',
                          subtitle:
                              'Simulated accelerometer motion anomaly detector',
                          status: telemetry.fallStatus,
                          confidence: telemetry.fallConfidence,
                          icon: Icons.personal_injury,
                          color: Colors.red.shade600,
                          context: context,
                        ),
                        const SizedBox(height: 12),

                        // 12.2 Test Fall Anomaly Notification Button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _triggerTestFallAnomaly,
                            icon: const Icon(Icons.notification_important,
                                color: Colors.white, size: 20),
                            label: const Text(
                              'Test Fall Anomaly Notification',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red.shade700,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 12.3 Distress Voice Threat Analyzer
                        _buildDiagnosticCard(
                          title: 'Distress Voice Threat Analyzer',
                          subtitle:
                              'Synthetic telemetry scanner (offline demo)',
                          status: telemetry.voiceStatus,
                          confidence: telemetry.voiceConfidence,
                          icon: Icons.record_voice_over,
                          color: Colors.orange.shade700,
                          context: context,
                        ),
                        const SizedBox(height: 12),

                        // 12.4 Smartwatch Health Monitoring (Future Scope)
                        Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: isDark
                                  ? Colors.grey.shade800
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: theme.primaryColor
                                            .withValues(alpha: 0.12),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.watch_outlined,
                                              color: theme.primaryColor,
                                              size: 20),
                                          const SizedBox(width: 4),
                                          const Icon(Icons.favorite,
                                              color: Colors.redAccent,
                                              size: 16),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Smartwatch Health Monitoring',
                                            style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Wearable physiological telemetry',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: isDark
                                                  ? Colors.grey.shade400
                                                  : Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? Colors.blueGrey.shade900
                                            : Colors.blueGrey.shade50,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: isDark
                                              ? Colors.blueGrey.shade700
                                              : Colors.blueGrey.shade300,
                                        ),
                                      ),
                                      child: Text(
                                        'FUTURE SCOPE',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.8,
                                          color: isDark
                                              ? Colors.blue.shade200
                                              : Colors.blueGrey.shade800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF1E1E1E)
                                        : Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isDark
                                          ? Colors.grey.shade800
                                          : Colors.grey.shade300,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.info_outline,
                                            size: 16,
                                            color: isDark
                                                ? Colors.blue.shade300
                                                : Colors.blue.shade700,
                                          ),
                                          const SizedBox(width: 6),
                                          const Text(
                                            'Smartwatch Required',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Heart-rate and blood-pressure monitoring will be available in a future version through integration with a compatible smartwatch or wearable device. Pairing support is not yet implemented.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          height: 1.4,
                                          color: isDark
                                              ? Colors.grey.shade300
                                              : Colors.grey.shade700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      showDialog(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          title: const Row(
                                            children: [
                                              Icon(Icons.watch_outlined,
                                                  color: Colors.blue),
                                              SizedBox(width: 10),
                                              Text('Future Wearable Scope',
                                                  style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.bold)),
                                            ],
                                          ),
                                          content: const Text(
                                            'Smartwatch-based heart-rate and blood-pressure monitoring is planned for a future version. '
                                            'The current implementation does not acquire physiological measurements. '
                                            'Current safety analysis uses accelerometer/gyroscope-based fall detection and location-history anomaly detection.\n\n'
                                            'No smartwatch pairing is initiated in this release.',
                                            style: TextStyle(
                                                fontSize: 13, height: 1.4),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx),
                                              child: const Text('Understood'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                    icon:
                                        const Icon(Icons.lock_clock, size: 16),
                                    label: const Text(
                                      'Smartwatch Integration — Coming Soon',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 12.5 AI Route Track
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.route,
                                      color: Colors.blue, size: 22),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'AI Route Safety Track',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        safetyProvider.isTrackingLocation
                                            ? 'Tracking active • Anomaly path detector'
                                            : 'Tracking standby',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: isDark
                                              ? Colors.grey.shade400
                                              : Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: telemetry.routeStatus
                                            .contains('Warning')
                                        ? Colors.orange.withValues(alpha: 0.15)
                                        : Colors.green.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    telemetry.routeStatus.toUpperCase(),
                                    style: TextStyle(
                                      color: telemetry.routeStatus
                                              .contains('Warning')
                                          ? Colors.orange.shade800
                                          : Colors.green,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 12.6 NOVA System Console Panel
                Container(
                  height: 175,
                  width: double.infinity,
                  color: const Color(0xFF0A0A0A),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.greenAccent),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'NOVA SYSTEM CONSOLE (5s TICK)',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.greenAccent,
                                fontFamily: 'monospace',
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              safetyProvider.emergencyTriggerEnabled
                                  ? 'SMART SCANS: ON'
                                  : 'SMART SCANS: OFF',
                              style: const TextStyle(
                                color: Colors.greenAccent,
                                fontSize: 9,
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: Colors.green, thickness: 0.5),
                      Expanded(
                        child: ListView.builder(
                          reverse: false,
                          itemCount: _consoleLogs.length,
                          itemBuilder: (context, index) {
                            return Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 1.5),
                              child: Text(
                                _consoleLogs[index],
                                style: const TextStyle(
                                  color: Color(0xFF80FF80),
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Tab 2: Data Science Lab
            _buildDataScienceLab(context, safetyProvider),
          ],
        ),
      ),
    );
  }
}
