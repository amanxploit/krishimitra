import 'package:flutter_test/flutter_test.dart';
import 'package:krishimitra/services/weather_service.dart';

void main() {
  group('WeatherService', () {
    test('formatTemperature returns correct format', () {
      expect(WeatherService.formatTemperature(25.6), '26°C');
      expect(WeatherService.formatTemperature(25.4), '25°C');
      expect(WeatherService.formatTemperature(0), '0°C');
      expect(WeatherService.formatTemperature(-5.5), '-6°C');
    });

    test('formatHumidity returns correct format', () {
      expect(WeatherService.formatHumidity(65), '65%');
      expect(WeatherService.formatHumidity(0), '0%');
      expect(WeatherService.formatHumidity(100), '100%');
    });

    test('getWeatherIconUrl returns correct URL format', () {
      expect(
        WeatherService.getWeatherIconUrl('01d'),
        'https://openweathermap.org/img/wn/01d@2x.png',
      );
      expect(
        WeatherService.getWeatherIconUrl('10n'),
        'https://openweathermap.org/img/wn/10n@2x.png',
      );
    });

    test('getWeatherCondition and getWeatherDescription work with mock data', () {
      // Create mock data similar to what _getMockWeatherData returns
      final mockData = {
        'city_name': 'New Delhi',
        'main': {
          'temp': 28.5,
          'humidity': 65,
        },
        'weather': [
          {
            'main': 'Clear',
            'description': 'clear sky',
            'icon': '01d',
          }
        ],
        'wind': {
          'speed': 3.5,
        },
        'dt': DateTime.now().millisecondsSinceEpoch ~/ 1000,
      };
      
      expect(WeatherService.getWeatherCondition(mockData), 'Clear');
      expect(WeatherService.getWeatherDescription(mockData), 'clear sky');
    });

    test('getWeatherCondition and getWeatherDescription handle missing data', () {
      final emptyData = <String, dynamic>{};
      final noWeatherArray = {'weather': []};
      final nullWeather = {'weather': null};
      
      expect(WeatherService.getWeatherCondition(emptyData), 'Unknown');
      expect(WeatherService.getWeatherCondition(noWeatherArray), 'Unknown');
      expect(WeatherService.getWeatherCondition(nullWeather), 'Unknown');
      
      expect(WeatherService.getWeatherDescription(emptyData), 'Unknown');
      expect(WeatherService.getWeatherDescription(noWeatherArray), 'Unknown');
      expect(WeatherService.getWeatherDescription(nullWeather), 'Unknown');
    });
  });
}