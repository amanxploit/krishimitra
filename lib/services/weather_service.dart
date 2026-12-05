import 'dart:convert';
import 'package:http/http.dart' as http;

/// Free weather data from Open-Meteo (no API key required)
class WeatherService {
  static Future<Map<String, dynamic>> fetch({
    required double lat,
    required double lng,
  }) async {
    try {
      final res = await http.get(
        Uri.parse(
          'https://api.open-meteo.com/v1/forecast'
          '?latitude=$lat&longitude=$lng'
          '&current=temperature_2m,relative_humidity_2m,precipitation,wind_speed_10m'
          '&daily=precipitation_probability_max'
          '&forecast_days=1&timezone=auto',
        ),
      ).timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) {
        return null;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final cur = data['current'] as Map<String, dynamic>;
      final daily = data['daily'] as Map<String, dynamic>?;
      final chances = daily?['precipitation_probability_max'] as List?;

      return {
        'temp': (cur['temperature_2m'] as num).toDouble(),
        'humidity': (cur['relative_humidity_2m'] as num).round(),
        'windKmh': (cur['wind_speed_10m'] as num).toDouble(),
        'precipitationMm': (cur['precipitation'] as num?)?.toDouble() ?? 0,
        'rainChance': (chances != null && chances.isNotEmpty && chances.first != null)
            ? (chances.first as num).round()
            : 0,
      };
    } catch (_) {
      return null;
    }
  }

  /// Weather-based farming advisory.
  static List<Map<String, dynamic>> buildAdvisories(
    Map<String, dynamic> w, {
    required bool fungal,
  }) {
    final list = <Map<String, dynamic>>[];

    if (w['rainChance'] >= 60 || w['precipitationMm'] > 0.5) {
      list.add({
        'level': 'bad',
        'title': 'Do not spray today',
        'message': 'Rain is likely (${w['rainChance']}% chance). Rain washes the spray off '
            'the leaves and wastes money. Spray on the next dry day.',
      );
    } else if (w['windKmh'] >= 20) {
      list.add(FieldAdvisory.bad(
        'Too windy to spray',
        'Wind is ${w['windKmh'].round()} km/h and the spray will drift away. '
            'Try early morning when the air is calm.',
      ).toMap());
    } else if (w['temp'] >= 35) {
      list.add(FieldAdvisory.caution(
        'Spray early morning or evening',
        'It is ${w['temp'].round()}°C. Spraying in midday heat can burn '
            'leaves and the spray dries too fast.',
      ).toMap());
    } else {
      list.add(FieldAdvisory.good(
        'Good weather for spraying',
        'Dry and calm. Early morning or late afternoon is best.',
      ).toMap());
    }

    if (fungal && (w['humidity'] >= 80 || w['rainChance'] >= 50)) {
      list.add(FieldAdvisory.caution(
        'Disease can spread fast now',
        'Humidity is ${w['humidity']}%. Wet, humid weather helps fungus spread. '
            'Check nearby plants and start treatment within 1 to 2 days.',
      ).toMap());
    }

    return list;
  }
}

class FieldWeather {
  final double temp;
  final int humidity;
  final double windKmh;
  final double precipitationMm;
  final int rainChance;

  const FieldWeather({
    required this.temp,
    required this.humidity,
    required this.windKmh,
    required this.precipitationMm,
    required this.rainChance,
  });

  Map<String, dynamic> toMap() {
    return {
      'temp': temp,
      'humidity': humidity,
      'windKmh': windKmh,
      'precipitationMm': precipitationMm,
      'rainChance': rainChance,
    };
  }
}

enum AdvisoryLevel { good, caution, bad }

class FieldAdvisory {
  final AdvisoryLevel level;
  final String title;
  final String message;
  const FieldAdvisory(this.level, this.title, this.message);

  Map<String, dynamic> toMap() {
    return {
      'level': level.name,
      'title': title,
      'message': message,
    };
  }
}
