// Re-exports from field_context_service so home_screen.dart imports keep working.
// Weather data comes from Open-Meteo (free, no API key needed).
export '../services/field_context_service.dart'
    show
    FarmLocation,
    LocationService,
    LocationException,
    LocationIssue,
    WeatherService,
    FieldWeather,
    AdvisoryLevel,
    FieldAdvisory;
