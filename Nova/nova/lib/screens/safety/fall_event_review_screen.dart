import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:provider/provider.dart';
import '../../models/fall_detection_event.dart';
import '../../providers/auth_provider.dart';
import '../../providers/safety_provider.dart';
import '../../widgets/emergency_sms_draft_dialog.dart';

class FallEventReviewScreen extends StatefulWidget {
  final FallDetectionEvent event;

  const FallEventReviewScreen({super.key, required this.event});

  @override
  State<FallEventReviewScreen> createState() => _FallEventReviewScreenState();
}

class _FallEventReviewScreenState extends State<FallEventReviewScreen> {
  final MapController _mapController = MapController();
  bool _isProcessingAction = false;
  bool _isMapExpanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final safetyProvider = Provider.of<SafetyProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    final event = widget.event;
    final isPending = event.outcome == 'PENDING_RESPONSE';
    final isNotFound =
        event.outcome == 'NOT_FOUND' || event.outcome == 'UNRECORDED';
    final isResolved = !isPending && !isNotFound;

    final formattedEventTime =
        '${event.timestamp.year}-${event.timestamp.month.toString().padLeft(2, '0')}-${event.timestamp.day.toString().padLeft(2, '0')} ${event.timestamp.hour.toString().padLeft(2, '0')}:${event.timestamp.minute.toString().padLeft(2, '0')}:${event.timestamp.second.toString().padLeft(2, '0')}';

    // Determine best available location
    final bool hasEventCoords = event.latitude != null &&
        event.longitude != null &&
        (event.latitude != 0.0 || event.longitude != 0.0);

    final double effectiveLat = hasEventCoords
        ? event.latitude!
        : safetyProvider.currentLocation.latitude;
    final double effectiveLng = hasEventCoords
        ? event.longitude!
        : safetyProvider.currentLocation.longitude;
    final double effectiveAccuracy = hasEventCoords
        ? (event.locationAccuracy ?? 12.0)
        : safetyProvider.currentLocation.accuracy;
    final bool isDemoFallback =
        !hasEventCoords && safetyProvider.currentLocation.isDemoFallback;

    final String locationStatusLabel;
    final Color locationStatusColor;
    if (hasEventCoords) {
      locationStatusLabel = 'RECORDED EVENT GPS';
      locationStatusColor = Colors.green;
    } else if (isDemoFallback) {
      locationStatusLabel = 'LAST KNOWN (FALLBACK)';
      locationStatusColor = Colors.orange;
    } else {
      locationStatusLabel = 'LIVE GPS FIXED';
      locationStatusColor = Colors.green;
    }

    final bool hasValidCoordinates =
        (effectiveLat != 0.0 || effectiveLng != 0.0) &&
            effectiveLat >= -90.0 &&
            effectiveLat <= 90.0 &&
            effectiveLng >= -180.0 &&
            effectiveLng <= 180.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Fall Incident Review',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Prominent Status Banner
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isPending
                        ? [
                            Colors.red.shade900.withValues(alpha: 0.4),
                            Colors.orange.shade900.withValues(alpha: 0.3)
                          ]
                        : (isResolved
                            ? [
                                Colors.blueGrey.shade800,
                                Colors.blueGrey.shade900
                              ]
                            : [Colors.grey.shade800, Colors.grey.shade900]),
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isPending
                        ? Colors.redAccent.shade200
                        : (isResolved
                            ? Colors.lightGreenAccent.shade400
                            : Colors.grey),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      isPending
                          ? Icons.warning_amber_rounded
                          : (isResolved
                              ? Icons.check_circle_outline
                              : Icons.info_outline),
                      color: isPending
                          ? Colors.redAccent
                          : (isResolved
                              ? Colors.lightGreenAccent
                              : Colors.amberAccent),
                      size: 48,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isPending
                          ? 'Potential Fall Detected'
                          : (isResolved
                              ? 'Incident Resolved (${event.outcome})'
                              : 'Event Notice (${event.outcome})'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: isPending
                            ? Colors.redAccent.shade100
                            : (isResolved
                                ? Colors.white
                                : Colors.amber.shade200),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Recorded: $formattedEventTime',
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? Colors.grey.shade300
                            : Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 2. Sensor Telemetry Evidence Card
              Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.sensors, color: theme.colorScheme.primary),
                          const SizedBox(width: 10),
                          const Text(
                            'Sensor Telemetry Evidence',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      _buildMetricRow(
                        label: 'Peak G-Force Impact',
                        value: '${event.peakImpactG.toStringAsFixed(2)} G',
                        icon: Icons.speed,
                        highlightColor: event.peakImpactG >= 3.0
                            ? Colors.redAccent
                            : Colors.orange,
                      ),
                      const SizedBox(height: 12),
                      _buildMetricRow(
                        label: 'Rotational Velocity',
                        value:
                            '${event.rotationalVelocity.toStringAsFixed(2)} rad/s',
                        icon: Icons.rotate_right,
                      ),
                      const SizedBox(height: 12),
                      _buildMetricRow(
                        label: 'ML Model Confidence',
                        value:
                            '${(event.confidenceScore * 100).toStringAsFixed(0)}%',
                        icon: Icons.psychology,
                        highlightColor: Colors.greenAccent.shade400,
                      ),
                      const SizedBox(height: 12),
                      _buildMetricRow(
                        label: 'Data Stream Source',
                        value: event.isSimulated
                            ? 'Simulated Diagnostics'
                            : 'Real Hardware Sensors',
                        icon: Icons.memory,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // 3. Location & GPS Context Card with Embedded Map Preview
              Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.location_on,
                              color: Colors.blueAccent),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Incident Location & Coordinates',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color:
                                  locationStatusColor.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: locationStatusColor.withValues(
                                      alpha: 0.4)),
                            ),
                            child: Text(
                              locationStatusLabel,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: locationStatusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      if (hasValidCoordinates) ...[
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Lat: ${effectiveLat.toStringAsFixed(6)}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Lng: ${effectiveLng.toStringAsFixed(6)}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '±${effectiveAccuracy.toStringAsFixed(1)}m',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Visible Map Preview
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: SizedBox(
                            height: _isMapExpanded ? 320 : 190,
                            child: FlutterMap(
                              mapController: _mapController,
                              options: MapOptions(
                                initialCenter:
                                    ll.LatLng(effectiveLat, effectiveLng),
                                initialZoom: 15.0,
                                minZoom: 3.0,
                                maxZoom: 18.0,
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate: isDark
                                      ? 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png'
                                      : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  subdomains: const ['a', 'b', 'c'],
                                  userAgentPackageName: 'com.example.nova',
                                ),
                                CircleLayer(
                                  circles: [
                                    CircleMarker(
                                      point:
                                          ll.LatLng(effectiveLat, effectiveLng),
                                      radius: 32,
                                      useRadiusInMeter: false,
                                      color: Colors.blueAccent
                                          .withValues(alpha: 0.18),
                                      borderColor: Colors.blueAccent
                                          .withValues(alpha: 0.8),
                                      borderStrokeWidth: 1.5,
                                    ),
                                  ],
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point:
                                          ll.LatLng(effectiveLat, effectiveLng),
                                      width: 44,
                                      height: 44,
                                      child: const Icon(
                                        Icons.location_on,
                                        color: Colors.redAccent,
                                        size: 42,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 10),

                        // Map Action Control
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                isDemoFallback
                                    ? 'Simulated / Last Known location'
                                    : 'OpenStreetMap Live Coordinates',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark
                                      ? Colors.grey.shade400
                                      : Colors.grey.shade600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: () {
                                setState(() {
                                  _isMapExpanded = !_isMapExpanded;
                                });
                              },
                              icon: Icon(
                                _isMapExpanded
                                    ? Icons.fullscreen_exit
                                    : Icons.fullscreen,
                                size: 16,
                              ),
                              label: Text(
                                _isMapExpanded ? 'Collapse' : 'View on Map',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade900,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.location_off, color: Colors.amber),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Location coordinates are unavailable for this incident record.',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 28),

              // 4. Action Buttons (I'm Okay / Request Help)
              if (isPending) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isProcessingAction
                            ? null
                            : () async {
                                setState(() => _isProcessingAction = true);
                                if (context.mounted) {
                                  Navigator.of(context).pop();
                                }
                                await safetyProvider.dismissActiveFallAsSafe(
                                    event: event);
                              },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          side: BorderSide(color: Colors.grey.shade600),
                        ),
                        child: const Text(
                          "I'm Okay",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isProcessingAction
                            ? null
                            : () async {
                                setState(() => _isProcessingAction = true);
                                await safetyProvider.confirmActiveFallHelp(
                                  event: event,
                                  userName: authProvider.currentUser?.name,
                                );

                                if (context.mounted) {
                                  Navigator.of(context).pushReplacement(
                                    MaterialPageRoute(
                                      builder: (_) => Scaffold(
                                        backgroundColor: Colors.black54,
                                        body: Center(
                                          child: EmergencySmsDraftDialog(
                                            incidentId: event.id,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text(
                          'Request Help',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text(
                    'Close Review',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricRow({
    required String label,
    required String value,
    required IconData icon,
    Color? highlightColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: highlightColor ?? Colors.grey),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: highlightColor,
          ),
        ),
      ],
    );
  }
}
