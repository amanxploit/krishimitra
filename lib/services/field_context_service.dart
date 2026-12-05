import 'dart:async';
import 'dart:convert';

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

// ─────────────────────────────────────────────────────────────
//  LOCATION  (geolocator ^10.1.0 + geocoding ^4.0.0)
// ─────────────────────────────────────────────────────────────

class FarmLocation {
  final double latitude;
  final double longitude;
  final String? village;
  final String? district;
  final String? state;
  final String? country;

  const FarmLocation({
    required this.latitude,
    required this.longitude,
    this.village,
    this.district,
    this.state,
    this.country,
  });

  /// "Kothrud, Pune" style label for the header.
  String get shortLabel {
    final parts = <String>[
      if (_has(village)) village!,
      if (_has(district) && district != village) district!,
    ];
    if (parts.isEmpty && _has(state)) return state!;
    if (parts.isEmpty) return coordinates;
    return parts.join(', ');
  }

  /// "Kothrud, Pune, Maharashtra, India"
  String get fullLabel {
    final parts = <String>[
      if (_has(village)) village!,
      if (_has(district) && district != village) district!,
      if (_has(state)) state!,
      if (_has(country)) country!,
    ];
    return parts.isEmpty ? coordinates : parts.join(', ');
  }

  String get coordinates =>
      '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}';

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        'village': village,
        'district': district,
        'state': state,
        'country': country,
        'label': fullLabel,
      };

  static bool _has(String? s) => s != null && s.trim().isNotEmpty;
}

enum LocationIssue { serviceOff, denied, deniedForever, unavailable }

class LocationException implements Exception {
  final LocationIssue issue;
  final String message;
  const LocationException(this.issue, this.message);

  /// Text for the button that fixes this problem.
  String get actionLabel {
    switch (issue) {
      case LocationIssue.serviceOff:
        return 'Turn on GPS';
      case LocationIssue.deniedForever:
        return 'Open settings';
      case LocationIssue.denied:
      case LocationIssue.unavailable:
        return 'Try again';
    }
  }

  /// True when the fix happens in system settings (so we should reload
  /// the location after the person comes back).
  bool get opensSettings =>
      issue == LocationIssue.serviceOff || issue == LocationIssue.deniedForever;

  @override
  String toString() => message;
}

class LocationService {
  static Future<FarmLocation> getCurrentLocation() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw const LocationException(
        LocationIssue.serviceOff,
        'GPS is switched off. Turn it on to get weather and local advice for your field.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationException(
        LocationIssue.denied,
        'Location permission is needed for local weather and spray advice.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        LocationIssue.deniedForever,
        'Location is blocked. Allow it in app settings to get local advice.',
      );
    }

    Position position;
    try {
      position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 15),
      );
    } on TimeoutException {
      final last = await Geolocator.getLastKnownPosition();
      if (last == null) {
        throw const LocationException(
          LocationIssue.unavailable,
          'Could not get your position. Move to an open area and try again.',
        );
      }
      position = last;
    } catch (_) {
      throw const LocationException(
        LocationIssue.unavailable,
        'Could not get your position. Please try again.',
      );
    }

    // Place name is a nice-to-have. If geocoding fails (offline, etc.)
    // we still return the coordinates so weather keeps working.
    String? village, district, state, country;
    try {
      final marks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      ).timeout(const Duration(seconds: 8));
      if (marks.isNotEmpty) {
        final p = marks.first;
        village = _firstNonEmpty([p.subLocality, p.locality, p.name]);
        district = _firstNonEmpty([p.subAdministrativeArea, p.locality]);
        state = _firstNonEmpty([p.administrativeArea]);
        country = _firstNonEmpty([p.country]);
      }
    } catch (_) {}

    return FarmLocation(
      latitude: position.latitude,
      longitude: position.longitude,
      village: village,
      district: district,
      state: state,
      country: country,
    );
  }

  static Future<void> openFixSettings(LocationIssue issue) async {
    if (issue == LocationIssue.serviceOff) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }

  static String? _firstNonEmpty(List<String?> values) {
    for (final v in values) {
      if (v != null && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }
}

// ─────────────────────────────────────────────────────────────
//  WEATHER  (Open-Meteo: free, no API key)
// ─────────────────────────────────────────────────────────────

class FieldWeather {
  final double temperatureC;
  final int humidity;
  final double windKmh;
  final double precipitationMm;
  final int rainChance; // today's max chance of rain, 0-100

  const FieldWeather({
    required this.temperatureC,
    required this.humidity,
    required this.windKmh,
    required this.precipitationMm,
    required this.rainChance,
  });
}

enum AdvisoryLevel { good, caution, bad }

class FieldAdvisory {
  final AdvisoryLevel level;
  final String title;
  final String message;
  const FieldAdvisory(this.level, this.title, this.message);
}

class WeatherService {
  static Future<FieldWeather?> fetch(double lat, double lng) async {
    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=$lat&longitude=$lng'
        '&current=temperature_2m,relative_humidity_2m,precipitation,wind_speed_10m'
        '&daily=precipitation_probability_max'
        '&forecast_days=1&timezone=auto',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;

      final data = json.decode(res.body) as Map<String, dynamic>;
      final cur = data['current'] as Map<String, dynamic>;
      final daily = data['daily'] as Map<String, dynamic>?;
      final chances = daily?['precipitation_probability_max'] as List?;

      return FieldWeather(
        temperatureC: (cur['temperature_2m'] as num).toDouble(),
        humidity: (cur['relative_humidity_2m'] as num).round(),
        windKmh: (cur['wind_speed_10m'] as num).toDouble(),
        precipitationMm: (cur['precipitation'] as num?)?.toDouble() ?? 0,
        rainChance: (chances != null && chances.isNotEmpty && chances.first != null)
            ? (chances.first as num).round()
            : 0,
      );
    } catch (_) {
      return null;
    }
  }

  /// Plain-language advice that depends on today's weather.
  /// [fungal] = the problem spreads in wet / humid conditions.
  static List<FieldAdvisory> buildAdvisories(
    FieldWeather w, {
    required bool fungal,
  }) {
    final list = <FieldAdvisory>[];

    if (w.rainChance >= 60 || w.precipitationMm > 0.5) {
      list.add(FieldAdvisory(
        AdvisoryLevel.bad,
        'Do not spray today',
        'Rain is likely (${w.rainChance}% chance). Rain washes the spray off '
            'the leaves and wastes money. Spray on the next dry day.',
      ));
    } else if (w.windKmh >= 20) {
      list.add(FieldAdvisory(
        AdvisoryLevel.bad,
        'Too windy to spray',
        'Wind is ${w.windKmh.round()} km/h and the spray will drift away. '
            'Try early morning when the air is calm.',
      ));
    } else if (w.temperatureC >= 35) {
      list.add(FieldAdvisory(
        AdvisoryLevel.caution,
        'Spray early morning or evening',
        'It is ${w.temperatureC.round()}°C. Spraying in midday heat can burn '
            'leaves and the spray dries too fast.',
      ));
    } else {
      list.add(const FieldAdvisory(
        AdvisoryLevel.good,
        'Good weather for spraying',
        'Dry and calm. Early morning or late afternoon is best.',
      ));
    }

    if (fungal && (w.humidity >= 80 || w.rainChance >= 50)) {
      list.add(FieldAdvisory(
        AdvisoryLevel.caution,
        'Disease can spread fast now',
        'Humidity is ${w.humidity}%. Wet, humid weather helps fungus spread. '
            'Check nearby plants and start treatment within 1 to 2 days.',
      ));
    }

    return list;
  }
}
