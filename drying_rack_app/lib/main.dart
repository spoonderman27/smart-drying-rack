import 'package:flutter/material.dart';

import 'blynk_api.dart';
import 'config.dart';
import 'dashboard_page.dart';
import 'theme.dart';
import 'weather.dart';

void main() {
  final api = BlynkApi(server: blynkServer, token: blynkToken);
  final weather = WeatherService(
    latitude: weatherLatitude,
    longitude: weatherLongitude,
    hoursAhead: rainLookAheadHours,
  );
  runApp(DryingRackApp(api: api, weather: weather));
}

class DryingRackApp extends StatelessWidget {
  const DryingRackApp({super.key, required this.api, required this.weather});

  final BlynkApi api;
  final WeatherService weather;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Drying Rack',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: DashboardPage(api: api, weather: weather),
    );
  }
}
