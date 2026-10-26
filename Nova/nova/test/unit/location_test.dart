import 'package:flutter_test/flutter_test.dart';
import 'package:nova/services/location_service.dart';

void main() {
  group('LocationService Unit Tests', () {
    test(
        'Default demo fallback coordinates return 9.53° N, 76.53° E with fallback label',
        () {
      final fallback = SafetyLocation.demoFallback(reason: 'Test');
      expect(fallback.latitude, 9.5300);
      expect(fallback.longitude, 76.5300);
      expect(fallback.isDemoFallback, isTrue);
      expect(fallback.statusDescription, contains('FALLBACK'));
      expect(fallback.statusDescription, contains('9.53° N, 76.53° E'));
    });

    test('LocationService getCurrentLocation falls back safely without crash',
        () async {
      final service = LocationService();
      final loc = await service.getCurrentLocation();
      expect(loc.latitude, isNotNull);
      expect(loc.longitude, isNotNull);
      expect(loc.statusDescription, isNotEmpty);
      service.dispose();
    });
  });
}
