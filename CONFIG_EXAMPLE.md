# Configuration Example

## Weather API Setup

To use real weather data instead of mock data, you need to configure an OpenWeatherMap API key.

### 1. Get Free API Key
1. Go to [OpenWeatherMap](https://openweathermap.org/api)
2. Sign up for a free account
3. Navigate to "My API Keys"
4. Copy your API key

### 2. Configure in Code
Edit `lib/services/weather_service.dart`:

```dart
class WeatherService {
  static const String _baseUrl = 'https://api.openweathermap.org/data/2.5/weather';
  // Replace with your actual API key
  static const String _apiKey = 'YOUR_ACTUAL_API_KEY_HERE';
  // ...
}
```

### 3. Free Tier Limits
- 60 calls/minute
- 1,000,000 calls/month
- Current weather data only
- Perfect for this application

### 4. Alternative Free Weather APIs
If you prefer other services:

**WeatherAPI.com**
- 1,000,000 calls/month free
- Current + forecast data
- Better documentation

**Open-Meteo**
- Completely free, no API key needed
- Good for basic weather data
- No registration required

**WeatherStack**
- 250 calls/month free
- Simple REST API
- Requires registration

### 5. Environment-Based Configuration (Recommended for Production)

Create a `.env` file (add to .gitignore):
```
OPENWEATHER_API_KEY=your_key_here
```

Use `flutter_dotenv` package:
```yaml
dependencies:
  flutter_dotenv: ^5.1.0
```

```dart
import 'package:flutter_dotenv/flutter_dotenv.dart';

// In weather_service.dart
static const String _apiKey = String.fromEnvironment('OPENWEATHER_API_KEY');
// Or with dotenv
final String _apiKey = dotenv.env['OPENWEATHER_API_KEY'] ?? '';
```

### 6. Testing Without API Key
The app automatically falls back to mock data when:
- No API key configured
- Network unavailable
- API returns error
- Location permission denied

Mock data simulates New Delhi weather conditions.