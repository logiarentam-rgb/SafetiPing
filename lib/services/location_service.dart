import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../models/location_model.dart';

class LocationService {
  static final LocationService _instance = LocationService._internal();

  factory LocationService() => _instance;
  LocationService._internal();

  Future<bool> requestLocationPermission() async {
    final status = await Geolocator.requestPermission();
    return status == LocationPermission.whileInUse ||
        status == LocationPermission.always;
  }

  Future<bool> hasLocationPermission() async {
    final status = await Geolocator.checkPermission();
    return status == LocationPermission.whileInUse ||
        status == LocationPermission.always;
  }

  Future<LocationData?> getCurrentLocation() async {
    try {
      final hasPermission = await hasLocationPermission();
      if (!hasPermission) return null;

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      return await _buildLocationData(
          position.latitude, position.longitude, position.accuracy);
    } catch (e) {
      return null;
    }
  }

  Stream<LocationData> getLocationStream(
      {Duration interval = const Duration(seconds: 5)}) {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).asyncMap((position) =>
        _buildLocationData(position.latitude, position.longitude, position.accuracy));
  }

  Future<LocationData> _buildLocationData(
      double lat, double lon, double accuracy) async {
    String? country, region, city, quarter, street, address;

    try {
      final parts = await _nominatimReverse(lat, lon);
      country = parts['country'];
      region = parts['region'];
      city = parts['city'];
      quarter = parts['quarter'];
      street = parts['street'];

      address = [street, quarter, city, region, country]
          .where((s) => s != null && s.isNotEmpty)
          .join(', ');
    } catch (_) {
      // geocoding failed – all address fields stay null
    }

    return LocationData(
      latitude: lat,
      longitude: lon,
      accuracy: accuracy,
      address: address,
      country: country,
      region: region,
      city: city,
      quarter: quarter,
      street: street,
      timestamp: DateTime.now(),
    );
  }

  /// Nominatim reverse geocoding — uses OpenStreetMap data, free, no API key.
  Future<Map<String, String?>> _nominatimReverse(double lat, double lon) async {
    final uri = Uri.parse(
      'https://nominatim.openstreetmap.org/reverse'
      '?format=json&lat=$lat&lon=$lon&addressdetails=1&zoom=18',
    );

    final response = await http.get(uri, headers: {
      'User-Agent': 'SafetiDing/1.0',
      'Accept-Language': 'en',
    }).timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) return {};

    // Decode as UTF-8 explicitly to avoid malformed UTF-16 in Flutter text
    final body = utf8.decode(response.bodyBytes, allowMalformed: true);
    final json = jsonDecode(body) as Map<String, dynamic>;
    final addr = (json['address'] as Map<String, dynamic>?) ?? {};

    // ── Explicit named city (high confidence) ─────────────────────────
    final rawCity = _firstNonEmpty([
      addr['city'] as String?,
      addr['town'] as String?,
      addr['municipality'] as String?,
    ]);

    // ── Village / hamlet — could be city OR quarter depending on context ─
    final rawVillage = _firstNonEmpty([
      addr['village'] as String?,
      addr['hamlet'] as String?,
    ]);

    // If we already have a city, the village is a sub-area (quarter)
    final city = rawCity ?? rawVillage;
    final villageAsQuarter = rawCity != null ? rawVillage : null;

    // ── Quarter — try all common field names used globally ─────────────
    final quarter = _firstNonEmpty([
      addr['quarter'] as String?,
      addr['neighbourhood'] as String?,
      addr['suburb'] as String?,
      addr['city_district'] as String?,
      villageAsQuarter,
      addr['locality'] as String?,
      addr['residential'] as String?,
      addr['allotments'] as String?,
      addr['isolated_dwelling'] as String?,
    ]);

    final region = _firstNonEmpty([
      addr['state'] as String?,
      addr['region'] as String?,
      addr['state_district'] as String?,
      // county only if nothing better
      if (rawCity != null) addr['county'] as String?,
    ]);

    final street = _joinStreet(
      addr['road'] as String?,
      addr['house_number'] as String?,
      addr['pedestrian'] as String?,
      addr['path'] as String?,
      addr['footway'] as String?,
    );

    return {
      'country': _clean(addr['country'] as String?),
      'region': _clean(region),
      'city': _clean(city),
      'quarter': _clean(quarter),
      'street': _clean(street),
    };
  }

  /// Strip lone surrogates (U+D800–U+DFFF) and control chars that cause
  /// Flutter's text renderer to throw "string is not well-formed UTF-16".
  String? _clean(String? s) {
    if (s == null) return null;
    try {
      final filtered = s.runes
          .where((r) =>
              r >= 0x20 &&            // drop control chars
              !(r >= 0xD800 && r <= 0xDFFF)) // drop lone surrogates
          .toList();
      final clean = String.fromCharCodes(filtered).trim();
      return clean.isEmpty ? null : clean;
    } catch (_) {
      return null;
    }
  }

  String? _firstNonEmpty(List<String?> candidates) {
    for (final c in candidates) {
      if (c != null && c.trim().isNotEmpty) return c.trim();
    }
    return null;
  }

  String? _joinStreet(String? road, String? number, String? pedestrian,
      String? path, String? footway) {
    final base = road ?? pedestrian ?? footway ?? path;
    if (base == null || base.isEmpty) return null;
    if (number != null && number.isNotEmpty) return '$base $number';
    return base;
  }
}
