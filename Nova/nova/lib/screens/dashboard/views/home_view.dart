import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;
import '../../../providers/auth_provider.dart';
import '../../../providers/safety_provider.dart';
import '../../../services/location_service.dart';
import '../../../widgets/sos_button_widget.dart';
import '../../../widgets/emergency_sms_draft_dialog.dart';
import '../../ai_monitoring/ai_monitoring_screen.dart';

enum MapEngineType { openStreetMap, satelliteRadar, googleMaps }

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView>
    with SingleTickerProviderStateMixin {
  gmaps.GoogleMapController? _mapController;
  final MapController _osmMapController = MapController();
  MapEngineType _selectedMapEngine = MapEngineType.openStreetMap;
  double _currentZoom = 15.0;
  late AnimationController _radarPulseController;

  @override
  void initState() {
    super.initState();
    _radarPulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _radarPulseController.dispose();
    super.dispose();
  }

  void _showSOSConfirmationDialog(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final safetyProvider = Provider.of<SafetyProvider>(context, listen: false);

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: Colors.red, size: 28),
              const SizedBox(width: 8),
              Text(
                'Confirm SOS Alert',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: const Text(
            'Confirming will create a simulated emergency incident and record your available location coordinates in your safety timeline.\n\n(Demo Simulation: No actual emergency dispatch will be contacted).',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Cancel',
                style:
                    TextStyle(color: isDark ? Colors.white70 : Colors.black54),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext); // Close initial dialog
                final active = safetyProvider.activeAlert;
                final incidentId = active?.id ??
                    'SOS-${DateTime.now().millisecondsSinceEpoch.toRadixString(16).toUpperCase()}';

                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (draftCtx) => EmergencySmsDraftDialog(
                    incidentId: incidentId,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text(
                'Review & Draft SMS',
                style:
                    TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showResolveConfirmationDialog(BuildContext context) {
    final safetyProvider = Provider.of<SafetyProvider>(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 8),
            Text('Resolve Emergency Alert'),
          ],
        ),
        content: const Text(
          'Are you sure you want to resolve the active simulated SOS incident and return your security status to SECURE?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep Alerting'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await safetyProvider.resolveActiveSOS();
              if (mounted) {
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text(
                        'Active incident resolved. Status restored to SECURE.'),
                    backgroundColor: Colors.green,
                    duration: Duration(seconds: 3),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Resolve Alert',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildRadarMapContent(
      gmaps.LatLng userPos, bool isDark, ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF0D1B2A), const Color(0xFF1B263B)]
              : [const Color(0xFFE3F2FD), const Color(0xFFBBDEFB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Concentric radar circles
          ...List.generate(3, (i) {
            final s = (i + 1) * 60.0;
            return Container(
              width: s,
              height: s,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.blue.withValues(alpha: 0.25 - (i * 0.05)),
                  width: 1.2,
                ),
              ),
            );
          }),
          // Radar sweep pulse animation
          AnimatedBuilder(
            animation: _radarPulseController,
            builder: (context, child) {
              return Container(
                width: _radarPulseController.value * 200,
                height: _radarPulseController.value * 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.blueAccent.withValues(
                      alpha: (1.0 - _radarPulseController.value) * 0.4,
                    ),
                    width: 2,
                  ),
                ),
              );
            },
          ),
          // Crosshairs
          Positioned.fill(
            child: CustomPaint(
              painter:
                  _CrosshairPainter(color: Colors.blue.withValues(alpha: 0.25)),
            ),
          ),
          // Center location marker
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.red.withValues(alpha: 0.2),
                ),
                child:
                    const Icon(Icons.my_location, color: Colors.red, size: 24),
              ),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${userPos.latitude.toStringAsFixed(4)}° N, ${userPos.longitude.toStringAsFixed(4)}° E',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMapModeButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
    required ThemeData theme,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? theme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 11,
              color: isSelected
                  ? Colors.white
                  : (isDark ? Colors.grey.shade400 : Colors.grey.shade700),
            ),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: isSelected
                    ? Colors.white
                    : (isDark ? Colors.grey.shade400 : Colors.grey.shade700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapWidget(
      gmaps.LatLng userPos, SafetyLocation loc, bool isDark, ThemeData theme) {
    return Container(
      height: 230,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // 1. Primary Engine Display
          if (_selectedMapEngine == MapEngineType.satelliteRadar)
            _buildRadarMapContent(userPos, isDark, theme)
          else if (_selectedMapEngine == MapEngineType.googleMaps)
            gmaps.GoogleMap(
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              initialCameraPosition: gmaps.CameraPosition(
                target: userPos,
                zoom: 15,
              ),
              onMapCreated: (controller) {
                _mapController = controller;
              },
              markers: {
                gmaps.Marker(
                  markerId: const gmaps.MarkerId('live_user'),
                  position: userPos,
                  infoWindow: gmaps.InfoWindow(
                    title: 'NOVA Safety Position',
                    snippet:
                        'Acc: ±${loc.accuracy.toStringAsFixed(1)}m • ${loc.timestamp.toLocal().toString().split('.').first}',
                  ),
                  icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
                      gmaps.BitmapDescriptor.hueRed),
                )
              },
            )
          else
            // OpenStreetMap Live Rendering Engine (No API key restrictions, real street tiles)
            FlutterMap(
              mapController: _osmMapController,
              options: MapOptions(
                initialCenter: ll.LatLng(loc.latitude, loc.longitude),
                initialZoom: _currentZoom,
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
                // Outer Accuracy Ring
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: ll.LatLng(loc.latitude, loc.longitude),
                      radius: 34,
                      useRadiusInMeter: false,
                      color: Colors.blueAccent.withValues(alpha: 0.16),
                      borderColor: Colors.blueAccent.withValues(alpha: 0.7),
                      borderStrokeWidth: 1.5,
                    ),
                  ],
                ),
                // Custom Red Safety Position Pin
                MarkerLayer(
                  markers: [
                    Marker(
                      point: ll.LatLng(loc.latitude, loc.longitude),
                      width: 48,
                      height: 48,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 6,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.shield,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

          // 2. GPS Status Badge (Top-Left)
          Positioned(
            top: 10,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: (loc.isDemoFallback ? Colors.orange : Colors.green)
                    .withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    loc.isDemoFallback ? 'FALLBACK GPS' : 'LIVE GPS FIXED',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. Engine Switcher (Top-Right)
          Positioned(
            top: 10,
            right: 12,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: (isDark ? Colors.black87 : Colors.white)
                    .withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(9),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 5,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildMapModeButton(
                    label: 'OSM Live',
                    icon: Icons.public,
                    isSelected:
                        _selectedMapEngine == MapEngineType.openStreetMap,
                    onTap: () => setState(
                        () => _selectedMapEngine = MapEngineType.openStreetMap),
                    isDark: isDark,
                    theme: theme,
                  ),
                  _buildMapModeButton(
                    label: 'Radar',
                    icon: Icons.radar,
                    isSelected:
                        _selectedMapEngine == MapEngineType.satelliteRadar,
                    onTap: () => setState(() =>
                        _selectedMapEngine = MapEngineType.satelliteRadar),
                    isDark: isDark,
                    theme: theme,
                  ),
                  _buildMapModeButton(
                    label: 'Google',
                    icon: Icons.map,
                    isSelected: _selectedMapEngine == MapEngineType.googleMaps,
                    onTap: () => setState(
                        () => _selectedMapEngine = MapEngineType.googleMaps),
                    isDark: isDark,
                    theme: theme,
                  ),
                ],
              ),
            ),
          ),

          // 4. Zoom & Recenter Controls (Bottom-Right)
          if (_selectedMapEngine == MapEngineType.openStreetMap)
            Positioned(
              right: 10,
              bottom: 10,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.black87 : Colors.white)
                          .withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        InkWell(
                          onTap: () {
                            setState(() {
                              _currentZoom =
                                  (_currentZoom + 1).clamp(3.0, 18.0);
                              _osmMapController.move(
                                ll.LatLng(loc.latitude, loc.longitude),
                                _currentZoom,
                              );
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(Icons.add,
                                size: 16,
                                color: isDark ? Colors.white : Colors.black87),
                          ),
                        ),
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: isDark
                              ? Colors.grey.shade700
                              : Colors.grey.shade300,
                        ),
                        InkWell(
                          onTap: () {
                            setState(() {
                              _currentZoom =
                                  (_currentZoom - 1).clamp(3.0, 18.0);
                              _osmMapController.move(
                                ll.LatLng(loc.latitude, loc.longitude),
                                _currentZoom,
                              );
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(Icons.remove,
                                size: 16,
                                color: isDark ? Colors.white : Colors.black87),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  FloatingActionButton.small(
                    heroTag: 'map_recenter_btn',
                    backgroundColor: theme.primaryColor,
                    onPressed: () {
                      _osmMapController.move(
                        ll.LatLng(loc.latitude, loc.longitude),
                        _currentZoom,
                      );
                    },
                    child: const Icon(Icons.my_location,
                        color: Colors.white, size: 18),
                  ),
                ],
              ),
            )
          else if (_selectedMapEngine == MapEngineType.googleMaps)
            Positioned(
              right: 12,
              bottom: 12,
              child: FloatingActionButton.small(
                heroTag: 'map_recenter_btn_gmaps',
                backgroundColor: theme.primaryColor,
                onPressed: () {
                  _mapController
                      ?.animateCamera(gmaps.CameraUpdate.newLatLng(userPos));
                },
                child: const Icon(Icons.my_location,
                    color: Colors.white, size: 18),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final authProvider = Provider.of<AuthProvider>(context);
    final safetyProvider = Provider.of<SafetyProvider>(context);

    final String name = authProvider.currentUser?.name ?? 'Safety User';
    final loc = safetyProvider.currentLocation;
    final gmaps.LatLng userPos = gmaps.LatLng(loc.latitude, loc.longitude);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Welcome Card
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? [
                            safetyProvider.hasActiveAlert
                                ? const Color(0xFF4A0E0E)
                                : const Color(0xFF1E2D1E),
                            const Color(0xFF1E1E1E),
                          ]
                        : [
                            safetyProvider.hasActiveAlert
                                ? const Color(0xFFFFEBEE)
                                : const Color(0xFFE8F5E9),
                            Colors.white,
                          ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: safetyProvider.hasActiveAlert
                        ? Colors.red.withValues(alpha: isDark ? 0.4 : 0.25)
                        : Colors.green.withValues(alpha: isDark ? 0.3 : 0.2),
                    width: 1.5,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: (safetyProvider.hasActiveAlert
                                  ? Colors.red
                                  : Colors.green)
                              .withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.health_and_safety,
                          color: safetyProvider.hasActiveAlert
                              ? Colors.red
                              : Colors.green,
                          size: 32,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Welcome Back,',
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              name,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontSize: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Safety Status Pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: safetyProvider.hasActiveAlert
                              ? Colors.red.withValues(alpha: 0.15)
                              : Colors.green.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: safetyProvider.hasActiveAlert
                                    ? Colors.red
                                    : Colors.green,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              safetyProvider.hasActiveAlert
                                  ? 'ALERTING'
                                  : 'SECURE',
                              style: TextStyle(
                                color: safetyProvider.hasActiveAlert
                                    ? Colors.red
                                    : Colors.green,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Active Alert Resolution Banner
              if (safetyProvider.hasActiveAlert) ...[
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade900.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.red.shade400),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning, color: Colors.red),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Simulated SOS Incident Active',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red,
                                  fontSize: 13),
                            ),
                            Text(
                              'Emergency telemetry recording coordinates.',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.redAccent),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () =>
                            _showResolveConfirmationDialog(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text('Resolve',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ],

              // Pending Suspected Fall Anomaly Banner
              if (safetyProvider.activePendingFall != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade900.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(16),
                    border:
                        Border.all(color: Colors.orange.shade400, width: 1.5),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              color: Colors.orange, size: 26),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Suspected Fall Detected (${safetyProvider.activePendingFall!.peakImpactG.toStringAsFixed(1)}G)',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.orange,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'High-impact motion detected. Are you safe or do you require emergency assistance?',
                        style: TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () =>
                                safetyProvider.dismissActiveFallAsSafe(),
                            child: const Text("I'm Okay",
                                style: TextStyle(color: Colors.white)),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () =>
                                safetyProvider.confirmActiveFallHelp(
                              userName: authProvider.currentUser?.name,
                            ),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red),
                            child: const Text('Request Help',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),

              // Large SOS Circular Button (180px diameter with ripple)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                alignment: Alignment.center,
                child: SOSButtonWidget(
                  onPressed: () => _showSOSConfirmationDialog(context),
                  animate: !safetyProvider.hasActiveAlert,
                ),
              ),

              const SizedBox(height: 14),

              // AI Monitoring Shortcut Card & Battery Card
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          PageRouteBuilder(
                            pageBuilder: (context, anim, secAnim) =>
                                const AIMonitoringScreen(),
                            transitionsBuilder:
                                (context, anim, secAnim, child) {
                              return SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(1, 0),
                                  end: Offset.zero,
                                ).animate(CurvedAnimation(
                                    parent: anim, curve: Curves.easeInOut)),
                                child: child,
                              );
                            },
                          ),
                        );
                      },
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 16, horizontal: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.psychology,
                                      color: Colors.purple.shade600, size: 22),
                                  const SizedBox(width: 6),
                                  const Flexible(
                                    child: Text(
                                      'AI Diagnostics',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Tap for live sensor scanner',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: isDark
                                        ? Colors.grey.shade400
                                        : Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.battery_std,
                                    color: Colors.green.shade600, size: 22),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    '${safetyProvider.batteryLevel}% Charge',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              safetyProvider.isBatteryFallback
                                  ? 'Simulated battery read'
                                  : 'Device hardware power',
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // GPS Coordinates Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Icon(
                        loc.isDemoFallback
                            ? Icons.location_searching
                            : Icons.location_on,
                        color: loc.isDemoFallback ? Colors.orange : Colors.blue,
                        size: 26,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('GPS Coordinate Status',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14)),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: (loc.isDemoFallback
                                            ? Colors.orange
                                            : Colors.green)
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    loc.isDemoFallback
                                        ? 'DEMO FALLBACK'
                                        : 'LIVE GPS',
                                    style: TextStyle(
                                      color: loc.isDemoFallback
                                          ? Colors.orange.shade800
                                          : Colors.green,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Lat: ${loc.latitude.toStringAsFixed(6)}   Lon: ${loc.longitude.toStringAsFixed(6)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade700,
                                fontFamily: 'monospace',
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              loc.statusDescription,
                              style: TextStyle(
                                fontSize: 10,
                                color: isDark
                                    ? Colors.grey.shade500
                                    : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // Map & Offline Radar Visualization
              _buildMapWidget(userPos, loc, isDark, theme),
            ],
          ),
        ),
      ),
    );
  }
}

class _CrosshairPainter extends CustomPainter {
  final Color color;
  _CrosshairPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0;

    canvas.drawLine(
        Offset(size.width / 2, 0), Offset(size.width / 2, size.height), paint);
    canvas.drawLine(
        Offset(0, size.height / 2), Offset(size.width, size.height / 2), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
