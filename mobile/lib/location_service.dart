import 'dart:math';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';

/// Represents a candidate shop location used for proximity calculations.
class ShopLocationCandidate {
  /// The unique shop identifier.
  final String id;

  /// The human-readable name of the shop.
  final String name;

  /// The latitude coordinate, if recorded.
  final double? latitude;

  /// The longitude coordinate, if recorded.
  final double? longitude;

  /// Creates a [ShopLocationCandidate] instance.
  const ShopLocationCandidate({
    required this.id,
    required this.name,
    this.latitude,
    this.longitude,
  });
}

/// Represents a shop location match paired with calculated distance metrics.
class ShopLocationWithDistance {
  /// The unique shop identifier.
  final String id;

  /// The human-readable name of the shop.
  final String name;

  /// The latitude coordinate.
  final double? latitude;

  /// The longitude coordinate.
  final double? longitude;

  /// The calculated distance in meters.
  final double distanceMeters;

  /// The calculated distance in yards.
  final double distanceYards;

  /// Creates a [ShopLocationWithDistance] instance.
  const ShopLocationWithDistance({
    required this.id,
    required this.name,
    this.latitude,
    this.longitude,
    required this.distanceMeters,
    required this.distanceYards,
  });
}

/// Service providing geolocation distance calculations, proximity suggestions, and EXIF coordinate parsing.
class LocationService {
  /// Proximity radius in meters corresponding to 100 yards (91.44 meters).
  static const double defaultProximityRadiusMeters = 91.44;

  /// Earth's mean radius in meters.
  static const double earthRadiusMeters = 6371000.0;

  /// Converts meters to yards.
  static double metersToYards(double meters) => meters * 1.09361;

  /// Computes the great-circle distance in meters between two lat/lon pairs using the Haversine formula.
  static double distanceInMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_degToRad(lat1)) * cos(_degToRad(lat2)) * sin(dLon / 2) * sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  static double _degToRad(double degrees) => degrees * (pi / 180.0);

  /// Filters and returns candidate shops located within [maxDistanceMeters], sorted ascending by distance.
  static List<ShopLocationWithDistance> findNearbyShops({
    required double latitude,
    required double longitude,
    required List<ShopLocationCandidate> candidates,
    double maxDistanceMeters = defaultProximityRadiusMeters,
  }) {
    final matches = <ShopLocationWithDistance>[];

    for (final candidate in candidates) {
      final candLat = candidate.latitude;
      final candLon = candidate.longitude;
      if (candLat == null || candLon == null) continue;

      final dist = distanceInMeters(latitude, longitude, candLat, candLon);
      if (dist <= maxDistanceMeters) {
        matches.add(
          ShopLocationWithDistance(
            id: candidate.id,
            name: candidate.name,
            latitude: candLat,
            longitude: candLon,
            distanceMeters: dist,
            distanceYards: metersToYards(dist),
          ),
        );
      }
    }

    matches.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    return matches;
  }

  /// Attempts to extract latitude and longitude from image byte EXIF metadata.
  ///
  /// Returns `null` if no EXIF GPS IFD tag is found or parsing fails.
  static ({double latitude, double longitude})? extractGpsFromExifBytes(Uint8List bytes) {
    if (bytes.length < 32) return null;

    try {
      // Basic check for JPEG header (0xFF, 0xD8)
      if (bytes[0] != 0xFF || bytes[1] != 0xD8) return null;

      int offset = 2;
      while (offset < bytes.length - 4) {
        if (bytes[offset] != 0xFF) break;
        final marker = bytes[offset + 1];

        // End of image or SOS marker
        if (marker == 0xDA || marker == 0xD9) break;

        final length = (bytes[offset + 2] << 8) | bytes[offset + 3];
        if (marker == 0xE1 && offset + 4 + length <= bytes.length) {
          // APP1 marker (Exif header: 'E', 'x', 'i', 'f', 0x00, 0x00)
          if (bytes[offset + 4] == 0x45 &&
              bytes[offset + 5] == 0x78 &&
              bytes[offset + 6] == 0x69 &&
              bytes[offset + 7] == 0x66 &&
              bytes[offset + 8] == 0x00 &&
              bytes[offset + 9] == 0x00) {
            final tiffOffset = offset + 10;
            return _parseTiffGps(bytes, tiffOffset);
          }
        }
        offset += 2 + length;
      }
    } catch (_) {
      // Ignore corrupt EXIF tags and fallback to null
    }

    return null;
  }

  /// Parses TIFF header in EXIF APP1 for GPS SubIFD tags.
  static ({double latitude, double longitude})? _parseTiffGps(Uint8List bytes, int tiffStart) {
    if (tiffStart + 8 > bytes.length) return null;

    final isLittleEndian = bytes[tiffStart] == 0x49 && bytes[tiffStart + 1] == 0x49;
    int readUint16(int pos) {
      if (pos + 2 > bytes.length) return 0;
      return isLittleEndian
          ? (bytes[pos] | (bytes[pos + 1] << 8))
          : ((bytes[pos] << 8) | bytes[pos + 1]);
    }

    int readUint32(int pos) {
      if (pos + 4 > bytes.length) return 0;
      return isLittleEndian
          ? (bytes[pos] | (bytes[pos + 1] << 8) | (bytes[pos + 2] << 16) | (bytes[pos + 3] << 24))
          : ((bytes[pos] << 24) | (bytes[pos + 1] << 16) | (bytes[pos + 2] << 8) | bytes[pos + 3]);
    }

    final ifd0Offset = readUint32(tiffStart + 4);
    int currentIfd = tiffStart + ifd0Offset;
    if (currentIfd + 2 > bytes.length) return null;

    final numEntries = readUint16(currentIfd);
    int? gpsIfdOffset;

    for (int i = 0; i < numEntries; i++) {
      final entryOffset = currentIfd + 2 + (i * 12);
      if (entryOffset + 12 > bytes.length) break;
      final tag = readUint16(entryOffset);
      if (tag == 0x8825) {
        // GPS IFD Pointer Tag
        gpsIfdOffset = readUint32(entryOffset + 8);
        break;
      }
    }

    if (gpsIfdOffset == null) return null;
    final gpsIfd = tiffStart + gpsIfdOffset;
    if (gpsIfd + 2 > bytes.length) return null;

    final numGpsEntries = readUint16(gpsIfd);
    String? latRef;
    String? lonRef;
    List<double>? latDms;
    List<double>? lonDms;

    for (int i = 0; i < numGpsEntries; i++) {
      final entryOffset = gpsIfd + 2 + (i * 12);
      if (entryOffset + 12 > bytes.length) break;
      final tag = readUint16(entryOffset);
      final valOffset = readUint32(entryOffset + 8);

      if (tag == 0x0001) {
        // GPSLatitudeRef
        latRef = String.fromCharCode(bytes[entryOffset + 8]);
      } else if (tag == 0x0002) {
        // GPSLatitude (3 rationals)
        latDms = _read3Rationals(bytes, tiffStart + valOffset, isLittleEndian);
      } else if (tag == 0x0003) {
        // GPSLongitudeRef
        lonRef = String.fromCharCode(bytes[entryOffset + 8]);
      } else if (tag == 0x0004) {
        // GPSLongitude (3 rationals)
        lonDms = _read3Rationals(bytes, tiffStart + valOffset, isLittleEndian);
      }
    }

    if (latDms != null && lonDms != null) {
      double lat = latDms[0] + (latDms[1] / 60.0) + (latDms[2] / 3600.0);
      double lon = lonDms[0] + (lonDms[1] / 60.0) + (lonDms[2] / 3600.0);
      if (latRef == 'S') lat = -lat;
      if (lonRef == 'W') lon = -lon;
      return (latitude: lat, longitude: lon);
    }

    return null;
  }

  static List<double>? _read3Rationals(Uint8List bytes, int offset, bool isLittleEndian) {
    if (offset + 24 > bytes.length) return null;
    int readUint32(int pos) {
      return isLittleEndian
          ? (bytes[pos] | (bytes[pos + 1] << 8) | (bytes[pos + 2] << 16) | (bytes[pos + 3] << 24))
          : ((bytes[pos] << 24) | (bytes[pos + 1] << 16) | (bytes[pos + 2] << 8) | bytes[pos + 3]);
    }

    final list = <double>[];
    for (int i = 0; i < 3; i++) {
      final num = readUint32(offset + (i * 8));
      final den = readUint32(offset + (i * 8) + 4);
      if (den == 0) return null;
      list.add(num / den);
    }
    return list;
  }

  /// Extracts coordinates from an [XFile] asynchronously.
  static Future<({double latitude, double longitude})?> extractGpsFromXFile(XFile file) async {
    try {
      final bytes = await file.readAsBytes();
      return extractGpsFromExifBytes(bytes);
    } catch (_) {
      return null;
    }
  }
}
