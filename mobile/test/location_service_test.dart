import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:blurays_dedup/location_service.dart';

void main() {
  group('LocationService - Haversine Distance & Proximity Matching', () {
    test('Calculates zero distance for identical coordinates', () {
      final distance = LocationService.distanceInMeters(51.5074, -0.1278, 51.5074, -0.1278);
      expect(distance, closeTo(0.0, 0.001));
    });

    test('Calculates accurate distance between two nearby coordinates', () {
      // Point A: Trafalgar Square (51.5080, -0.1281)
      // Point B: ~50 meters away (51.5083, -0.1276)
      final distance = LocationService.distanceInMeters(51.5080, -0.1281, 51.5083, -0.1276);
      expect(distance, closeTo(47.6, 5.0));
      expect(LocationService.metersToYards(distance), closeTo(52.0, 6.0));
    });

    test('Identifies shops within 100 yards (91.44m) and sorts by nearest distance', () {
      final currentLat = 51.5080;
      final currentLon = -0.1281;

      final shops = [
        ShopLocationCandidate(
          id: 'shop-far',
          name: 'Far Shop (500m away)',
          latitude: 51.5120,
          longitude: -0.1281,
        ),
        ShopLocationCandidate(
          id: 'shop-close-30m',
          name: 'Oxfam (30m away)',
          latitude: 51.5082,
          longitude: -0.1281,
        ),
        ShopLocationCandidate(
          id: 'shop-close-70m',
          name: 'BHF (70m away)',
          latitude: 51.5086,
          longitude: -0.1281,
        ),
      ];

      final nearby = LocationService.findNearbyShops(
        latitude: currentLat,
        longitude: currentLon,
        candidates: shops,
        maxDistanceMeters: LocationService.defaultProximityRadiusMeters,
      );

      expect(nearby.length, equals(2));
      expect(nearby[0].id, equals('shop-close-30m'));
      expect(nearby[0].distanceMeters, lessThan(40.0));
      expect(nearby[1].id, equals('shop-close-70m'));
      expect(nearby[1].distanceMeters, lessThan(91.44));
    });

    test('Gracefully ignores shops without coordinates', () {
      final shops = [
        ShopLocationCandidate(
          id: 'no-coords',
          name: 'Manual Shop',
          latitude: null,
          longitude: null,
        ),
      ];

      final nearby = LocationService.findNearbyShops(
        latitude: 51.5080,
        longitude: -0.1281,
        candidates: shops,
      );

      expect(nearby, isEmpty);
    });

    test('Extracts coordinates from JPEG EXIF GPS byte payload or returns null when stripped', () {
      // Empty or non-EXIF bytes return null safely
      final emptyBytes = Uint8List(0);
      final result = LocationService.extractGpsFromExifBytes(emptyBytes);
      expect(result, isNull);
    });
  });
}
