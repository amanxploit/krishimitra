import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class WeatherService {
  static const String _baseUrl = 'https://api.openweathermap.org/data/2.5/weather';
  // Your OpenWeatherMap API key
  static const String _apiKey = 'd6819a246624f56dd4593c596fbba36d';

  // Get current position
  static Future<Position> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Test if location services are enabled.
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception('Location permissions are permanently denied, we cannot request permissions.');
    }

    // When we reach here, permissions are granted and we can continue accessing the position of the device.
    return await Geolocator.getCurrentPosition();
  }

  // Get city name from coordinates
  static Future<String> _getCityName(Position position) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude, position.longitude);
      if (placemarks.isNotEmpty) {
        return placemarks.first.locality ?? 'Unknown';
      }
    } catch (e) {
      // Fallback if geocoding fails
      return 'Unknown';
    }
    return 'Unknown';
  }

  // Fetch weather data
  static Future<Map<String, dynamic>> getWeatherData() async {
    try {
      Position position = await _getCurrentLocation();
      String cityName = await _getCityName(position);

      final response = await http.get(Uri.parse(
          '$_baseUrl?lat=${position.latitude}&lon=${position.longitude}&appid=$_apiKey&units=metric'))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        Map<String, dynamic> data = json.decode(response.body);
        data['city_name'] = cityName;
        data['is_real_data'] = true;
        return data;
      } else if (response.statusCode == 401) {
        throw Exception('Invalid API key');
      } else if (response.statusCode == 429) {
        throw Exception('API rate limit exceeded');
      } else {
        throw Exception('API error: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Weather API failed: $e');
    }
  }

  // Format temperature
  static String formatTemperature(double temp) {
    return '${temp.round()}°C';
  }

  // Format humidity
  static String formatHumidity(int humidity) {
    return '$humidity%';
  }

  // Get weather icon URL
  static String getWeatherIconUrl(String iconCode) {
    return 'https://openweathermap.org/img/wn/$iconCode@2x.png';
  }

  // Get weather condition text
  static String getWeatherCondition(Map<String, dynamic> weatherData) {
    if (weatherData['weather'] != null && weatherData['weather'].isNotEmpty) {
      return weatherData['weather'][0]['main'];
    }
    return 'Unknown';
  }

  // Get weather description
  static String getWeatherDescription(Map<String, dynamic> weatherData) {
    if (weatherData['weather'] != null && weatherData['weather'].isNotEmpty) {
      return weatherData['weather'][0]['description'];
    }
    return 'Unknown';
  }
}