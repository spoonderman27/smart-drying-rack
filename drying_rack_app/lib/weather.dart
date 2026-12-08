import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class WeatherException implements Exception {
  const WeatherException(this.message);

  final String message;

  @override
  String toString() => message;
}

// weather now + highest rain chance in the next few hours
class WeatherReport {
  const WeatherReport({
    required this.temperature,
    required this.code,
    required this.rainChance,
    required this.fetchedAt,
  });

  factory WeatherReport.fromJson(Map<String, dynamic> json, DateTime fetchedAt) {
    final current = json['current'];
    final hourly = json['hourly'];
    final temperature = current is Map ? current['temperature_2m'] : null;
    final code = current is Map ? current['weather_code'] : null;
    final chances = hourly is Map ? hourly['precipitation_probability'] : null;

    // one value per hour, can be null
    var highest = 0;
    if (chances is List) {
      for (final chance in chances.whereType<num>()) {
        if (chance > highest) highest = chance.round();
      }
    }

    return WeatherReport(
      temperature: temperature is num ? temperature.toDouble() : null,
      code: code is num ? code.round() : null,
      rainChance: highest,
      fetchedAt: fetchedAt,
    );
  }

  final double? temperature;

  // WMO code: 0 clear, 61 light rain, 95 thunderstorm
  final int? code;

  // highest rain chance (%)
  final int rainChance;

  final DateTime fetchedAt;

  bool get rainingNow {
    final value = code;
    if (value == null) return false;
    return (value >= 51 && value <= 67) || // drizzle and rain
        (value >= 80 && value <= 82) || // rain showers
        value >= 95; // thunderstorms
  }

  bool isRainExpected(int chanceLimit) =>
      rainingNow || rainChance >= chanceLimit;

  String get description => describeWeather(code);
}

String describeWeather(int? code) {
  if (code == null) return 'No data';
  if (code == 0) return 'Clear sky';
  if (code == 1) return 'Mostly clear';
  if (code == 2) return 'Partly cloudy';
  if (code == 3) return 'Cloudy';
  if (code == 45 || code == 48) return 'Fog';
  if (code >= 51 && code <= 57) return 'Drizzle';
  if (code == 61 || code == 66) return 'Light rain';
  if (code == 63) return 'Rain';
  if (code == 65 || code == 67) return 'Heavy rain';
  if (code >= 71 && code <= 77) return 'Snow';
  if (code == 80) return 'Light showers';
  if (code == 81) return 'Showers';
  if (code == 82) return 'Heavy showers';
  if (code == 85 || code == 86) return 'Snow showers';
  if (code >= 95) return 'Thunderstorm';
  return 'Unknown';
}

// open-meteo.com forecast API (free, no key)
class WeatherService {
  WeatherService({
    required this.latitude,
    required this.longitude,
    required this.hoursAhead,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final double latitude;
  final double longitude;
  final int hoursAhead;
  final http.Client _client;

  static const _timeout = Duration(seconds: 10);

  // first value is the current hour, so ask for 1 more
  Uri get url => Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=$latitude&longitude=$longitude'
        '&current=temperature_2m,weather_code'
        '&hourly=precipitation_probability'
        '&forecast_hours=${hoursAhead + 1}'
        '&timezone=auto',
      );

  Future<WeatherReport> fetch() async {
    try {
      final response = await _client.get(url).timeout(_timeout);
      if (response.statusCode != 200) {
        throw WeatherException(
          'Weather error ${response.statusCode}. Try again later.',
        );
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw const WeatherException("Couldn't read the weather. Try again "
            "later.");
      }
      return WeatherReport.fromJson(data, DateTime.now());
    } on TimeoutException {
      throw const WeatherException('The weather is taking too long to load.');
    } on http.ClientException {
      throw const WeatherException(
        "Can't get the weather. Check your internet.",
      );
    } on FormatException {
      throw const WeatherException("Couldn't read the weather. Try again "
          "later.");
    }
  }

  void close() => _client.close();
}
