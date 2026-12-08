import 'dart:convert';

import 'package:drying_rack_app/blynk_api.dart';
import 'package:drying_rack_app/main.dart';
import 'package:drying_rack_app/rack_status.dart';
import 'package:drying_rack_app/weather.dart';
import 'package:drying_rack_app/widgets/reading_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('RackStatus', () {
    test('reads what the board sends', () {
      final status = RackStatus.fromBlynk({
        'v0': 'RAIN! Rack IN | Fan ON | Steady 1/2',
        'v1': 245.5,
        'v2': 30.1,
        'v3': 1,
        'v4': 83,
        'v5': 1,
        'v6': 1,
        'v7': 'http://172.20.10.5:81/stream',
        'v8': 24,
        'v9': 3,
        'v10': 2,
        'v13': 30,
      });

      expect(status.statusText, 'RAIN! Rack IN');
      expect(status.hangWeight, 30.0);
      expect(status.fanOn, isTrue);
      expect(status.isDrying, isTrue);
      expect(status.steadyChecks, 1);
      expect(status.checksToDry, 2);
      expect(status.phase, RackPhase.raining);
      expect(status.weight, 245.5);
      expect(status.humidity, 83.0);
      expect(status.rackIn, isTrue);
      expect(status.isOut, isFalse);
      expect(status.autoMode, isTrue);
      expect(status.fanMode, FanMode.on);
      expect(status.cameraUrl, 'http://172.20.10.5:81/stream');
      expect(status.coldLimit, 24.0);
      expect(status.checkSeconds, 3);
      expect(status.forecastAction, ForecastAction.bringIn);
    });

    test('tells a rain forecast apart from real rain', () {
      final status = RackStatus.fromBlynk({
        'v0': 'Rain forecast | Fan ON | Steady 0/2',
        'v3': 1,
      });
      expect(status.phase, RackPhase.forecast);
      expect(status.isRaining, isFalse);
      expect(status.isOut, isFalse);
    });

    test('drying inside is not drying outside', () {
      final status = RackStatus.fromBlynk({'v0': 'Drying inside | Steady 0/2'});
      expect(status.phase, RackPhase.rackIn);
      expect(status.isOut, isFalse);
    });

    test('dry clothes have no drying progress', () {
      final status = RackStatus.fromBlynk({'v0': 'Clothes dry', 'v3': 1});
      expect(status.phase, RackPhase.dry);
      expect(status.isDrying, isFalse);
      expect(status.steadyChecks, isNull);
    });

    test('knows when the rack came in because of the cold', () {
      final status = RackStatus.fromBlynk({'v0': 'Cold: Rack IN', 'v3': 1});
      expect(status.phase, RackPhase.cold);
      expect(status.isOut, isFalse);
    });

    test('ignores choices it does not know', () {
      final status = RackStatus.fromBlynk({
        'v0': 'Rack empty',
        'v6': 7,
        'v10': -1,
      });
      expect(status.fanMode, isNull);
      expect(status.forecastAction, isNull);
    });

    test('copes with text numbers and missing values', () {
      final status = RackStatus.fromBlynk({
        'v0': 'Drying outside | Steady 0/2',
        'v1': '120.0',
        'v3': 0,
      });

      expect(status.phase, RackPhase.drying);
      expect(status.fanOn, isFalse);
      expect(status.weight, 120.0);
      expect(status.temperature, isNull);
      expect(status.isOut, isTrue);
      expect(status.cameraUrl, isNull);
      expect(status.checkSeconds, isNull);
    });

    test('knows when the rack came in to weigh', () {
      final status = RackStatus.fromBlynk({
        'v0': 'Weighing clothes | Steady 1/2',
        'v3': 1,
      });
      expect(status.phase, RackPhase.weighing);
      expect(status.steadyChecks, 1);
      expect(status.isOut, isFalse);
    });

    test('knows when nothing has arrived yet', () {
      final status = RackStatus.fromBlynk({});
      expect(status.phase, RackPhase.noData);
    });
  });

  test('check times read nicely', () {
    expect(checkIntervalText(15), '15 s');
    expect(checkIntervalText(30), '30 s');
    expect(checkIntervalText(300), '5 min');
    expect(checkIntervalText(3), '3 s');
    expect(checkIntervalText(10), '10 s');
    expect(checkIntervalText(60), '1 min');
    expect(checkIntervalText(1800), '30 min');
    expect(checkIntervalText(3600), '1 h');
    expect(checkIntervalText(90), '90 s');
  });

  group('Weather', () {
    final sample = {
      'current': {
        'time': '2026-12-05T14:00',
        'interval': 900,
        'temperature_2m': 29.4,
        'weather_code': 3,
      },
      'hourly': {
        'time': [
          '2026-12-05T14:00',
          '2026-12-05T15:00',
          '2026-12-05T16:00',
          '2026-12-05T17:00',
        ],
        'precipitation_probability': [20, 45, 70, null],
      },
    };

    test('finds the highest chance of rain', () {
      final report = WeatherReport.fromJson(sample, DateTime(2026, 12, 5, 14));

      expect(report.temperature, 29.4);
      expect(report.code, 3);
      expect(report.description, 'Cloudy');
      expect(report.rainChance, 70);
      expect(report.rainingNow, isFalse);
      expect(report.isRainExpected(60), isTrue);
      expect(report.isRainExpected(80), isFalse);
    });

    test('rain right now counts even with a low chance', () {
      final report = WeatherReport.fromJson({
        'current': {'temperature_2m': 27.0, 'weather_code': 61},
        'hourly': {
          'precipitation_probability': [10],
        },
      }, DateTime(2026));

      expect(report.rainingNow, isTrue);
      expect(report.isRainExpected(60), isTrue);
      expect(report.description, 'Light rain');
    });

    test('asks Open-Meteo for the right things', () async {
      Uri? requested;
      final service = WeatherService(
        latitude: 6.03,
        longitude: 116.12,
        hoursAhead: 3,
        client: MockClient((request) async {
          requested = request.url;
          return http.Response(jsonEncode(sample), 200);
        }),
      );

      final report = await service.fetch();

      expect(requested?.host, 'api.open-meteo.com');
      expect(requested?.queryParameters['latitude'], '6.03');
      expect(requested?.queryParameters['longitude'], '116.12');
      expect(
        requested?.queryParameters['current'],
        'temperature_2m,weather_code',
      );
      expect(
        requested?.queryParameters['hourly'],
        'precipitation_probability',
      );
      expect(requested?.queryParameters['forecast_hours'], '4');
      expect(report.rainChance, 70);
    });

    test('turns a failed request into a clear message', () async {
      final service = WeatherService(
        latitude: 6.03,
        longitude: 116.12,
        hoursAhead: 3,
        client: MockClient((request) async => http.Response('busy', 503)),
      );

      await expectLater(service.fetch(), throwsA(isA<WeatherException>()));
    });
  });

  group('BlynkApi', () {
    test('reads all pins in one request', () async {
      Uri? requested;
      final api = BlynkApi(
        server: 'blynk.cloud',
        token: 'abc',
        client: MockClient((request) async {
          requested = request.url;
          return http.Response(
            jsonEncode({'v0': 'Drying outside', 'v1': 120}),
            200,
          );
        }),
      );

      final values = await api.read(['v0', 'v1']);

      expect(
        requested.toString(),
        'https://blynk.cloud/external/api/get?token=abc&v0&v1',
      );
      expect(values['v0'], 'Drying outside');
      expect(values['v1'], 120);
    });

    test('turns a bad token into a clear message', () async {
      final api = BlynkApi(
        server: 'blynk.cloud',
        token: 'wrong',
        client: MockClient(
          (request) async => http.Response(
            '{"error":{"message":"Invalid token."}}',
            400,
          ),
        ),
      );

      await expectLater(
        api.read(['v0']),
        throwsA(isA<BlynkException>()),
      );
    });
  });

  testWidgets('the whole app fits a small phone and the tabs work',
      (tester) async {
    // phone width (412) and very tall so every card gets built.
    // the test font is wider than the real one, so this is strict
    tester.view.physicalSize = const Size(1236, 7200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final api = BlynkApi(
      server: 'blynk.cloud',
      token: 'abc',
      client: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('isHardwareConnected')) {
          return http.Response('true', 200);
        }
        if (path.endsWith('get')) {
          return http.Response(
            jsonEncode({
              'v0': 'Drying outside | Steady 1/2',
              'v1': 30.5,
              'v2': 29.1,
              'v3': 0,
              'v4': 70,
              'v5': 1,
              'v6': 0,
              'v7': '',
              'v8': 24,
              'v9': 15,
              'v10': 2,
              'v13': 30,
            }),
            200,
          );
        }
        return http.Response('', 200); // writes
      }),
    );
    final weather = WeatherService(
      latitude: 6.03,
      longitude: 116.12,
      hoursAhead: 3,
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'current': {'temperature_2m': 29.4, 'weather_code': 80},
            'hourly': {
              'precipitation_probability': [20, 45, 70, 30],
            },
          }),
          200,
        ),
      ),
    );

    await tester.pumpWidget(DryingRackApp(api: api, weather: weather));
    await tester.pump(const Duration(seconds: 1));

    // Home
    expect(find.text('Drying outside'), findsOneWidget);
    expect(find.text('Weight stayed the same: 1 of 2 checks'), findsOneWidget);
    expect(find.text('Sensors'), findsOneWidget);
    expect(find.text('30.5'), findsOneWidget);

    // Weather
    await tester.tap(find.widgetWithText(NavigationDestination, 'Weather'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Bring the rack in'), findsOneWidget);
    expect(find.text('Light showers'), findsOneWidget);

    // Settings
    await tester.tap(find.widgetWithText(NavigationDestination, 'Settings'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Weigh the clothes every'), findsOneWidget);
    expect(find.text('Below 24 °C'), findsOneWidget);
    expect(find.text('Counts as clothes from'), findsOneWidget);
    expect(find.text('30 g'), findsOneWidget);
    expect(find.text('Zero the scale'), findsOneWidget);

    // Help sheet
    await tester.tap(find.byTooltip('How it works'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('How your rack works'), findsOneWidget);

    // remove the app so the timers stop
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reading tile shows its label, value and unit', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ReadingTile(
            icon: Icons.thermostat,
            label: 'Temperature',
            value: '30.1',
            unit: '°C',
          ),
        ),
      ),
    );

    expect(find.text('Temperature'), findsOneWidget);
    expect(find.text('30.1'), findsOneWidget);
    expect(find.text('°C'), findsOneWidget);
  });
}
