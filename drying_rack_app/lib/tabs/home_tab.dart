import 'package:flutter/material.dart';

import '../config.dart';
import '../rack_status.dart';
import '../theme.dart';
import '../weather.dart';
import '../widgets/rack_controls.dart';
import '../widgets/reading_tile.dart';
import '../widgets/sky_panel.dart';
import '../widgets/weight_trend.dart';
import 'weather_tab.dart';

// home tab
class HomeTab extends StatelessWidget {
  const HomeTab({
    super.key,
    required this.status,
    required this.weights,
    required this.weather,
    required this.testRain,
    required this.busy,
    required this.updatedAt,
    required this.onAutoModeChanged,
    required this.onBringIn,
    required this.onSendOut,
    required this.onOpenWeather,
  });

  final RackStatus? status;
  final List<double> weights;
  final WeatherReport? weather;
  final bool testRain;
  final bool busy;
  final DateTime? updatedAt;
  final ValueChanged<bool> onAutoModeChanged;
  final VoidCallback onBringIn;
  final VoidCallback onSendOut;
  final VoidCallback onOpenWeather;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Text(
          _greeting(DateTime.now()),
          style: textTheme.headlineSmall?.copyWith(
            color: AppColors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _updatedText(updatedAt),
          style: textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft),
        ),
        const SizedBox(height: 16),
        SkyPanel(status: status),
        const SizedBox(height: 16),
        RackControls(
          status: status,
          busy: busy,
          onAutoModeChanged: onAutoModeChanged,
          onBringIn: onBringIn,
          onSendOut: onSendOut,
        ),
        const SizedBox(height: 24),
        Text(
          'Sensors',
          style: textTheme.titleMedium?.copyWith(
            color: AppColors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        _Readings(status: status, weights: weights),
        const SizedBox(height: 16),
        _WeatherPeek(
          report: weather,
          testRain: testRain,
          action: status?.forecastAction,
          onTap: onOpenWeather,
        ),
      ],
    );
  }
}

String _greeting(DateTime now) {
  if (now.hour < 12) return 'Good morning';
  if (now.hour < 18) return 'Good afternoon';
  return 'Good evening';
}

String _updatedText(DateTime? time) {
  if (time == null) return 'Connecting to your rack…';
  String twoDigits(int n) => n.toString().padLeft(2, '0');
  return 'Updated at ${twoDigits(time.hour)}:${twoDigits(time.minute)}:'
      '${twoDigits(time.second)}';
}

// 2 x 2 sensor tiles
class _Readings extends StatelessWidget {
  const _Readings({required this.status, required this.weights});

  final RackStatus? status;
  final List<double> weights;

  @override
  Widget build(BuildContext context) {
    final current = status;
    final fanOn = current?.fanOn ?? false;
    final coldLimit = current?.coldLimit ?? 0;

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ReadingTile(
                  icon: Icons.monitor_weight_outlined,
                  label: 'Weight',
                  value: _format(current?.weight, 1),
                  unit: 'g',
                  note: _weightNote(current),
                  footer: weights.length > 1
                      ? WeightTrend(values: weights, color: AppColors.peg)
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ReadingTile(
                  icon: Icons.thermostat,
                  label: 'Temperature',
                  value: _format(current?.temperature, 1),
                  unit: '°C',
                  note: coldLimit > 0
                      ? 'Rack comes in below ${coldLimit.round()} °C'
                      : 'Around the rack',
                  color: AppColors.sunDark,
                  background: AppColors.sunSoft,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ReadingTile(
                  icon: Icons.water_drop_outlined,
                  label: 'Humidity',
                  value: _format(current?.humidity, 0),
                  unit: '%',
                  note: 'How wet the air is',
                  color: AppColors.water,
                  background: AppColors.waterSoft,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ReadingTile(
                  icon: Icons.air,
                  label: 'Fan',
                  value: current == null ? '--' : (fanOn ? 'On' : 'Off'),
                  note: _fanNote(current),
                  active: fanOn,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// remind to tare if the empty rack doesn't show 0 g
String _weightNote(RackStatus? status) {
  final weight = status?.weight;
  if (status?.phase == RackPhase.empty && weight != null && weight >= 2) {
    return 'Not 0 g? Press Zero in Settings';
  }
  // the scale only works inside, so outside this is the last weigh-in
  if (status != null && status.isOut) return 'At the last weigh-in';
  return 'On the rack';
}

String _fanNote(RackStatus? status) {
  final mode = status?.fanMode ?? FanMode.auto;
  if (mode == FanMode.on) return 'Set to always on';
  if (mode == FanMode.off) return 'Set to always off';
  return (status?.fanOn ?? false)
      ? 'Drying the clothes inside'
      : 'Turns on when wet clothes are inside';
}

String _format(double? value, int decimals) {
  if (value == null) return '--';
  return value.toStringAsFixed(decimals);
}

// small weather card, tap to open the weather tab
class _WeatherPeek extends StatelessWidget {
  const _WeatherPeek({
    required this.report,
    required this.testRain,
    required this.action,
    required this.onTap,
  });

  final WeatherReport? report;
  final bool testRain;
  final ForecastAction? action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final current = report;
    final temperature = current?.temperature;

    final String headline;
    final String detail;
    if (current == null) {
      headline = 'Weather in $weatherPlace';
      detail = 'Checking the forecast…';
    } else {
      headline = temperature == null
          ? current.description
          : '${temperature.round()} °C, ${current.description.toLowerCase()}';
      detail = testRain
          ? 'Test mode: pretending rain is coming'
          : '${current.rainChance}% chance of rain (next $rainLookAheadHours '
              'hours)';
    }

    return Material(
      color: AppColors.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: AppColors.waterSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  weatherIcon(current?.code),
                  color: AppColors.water,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      headline,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.inkSoft,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _actionText(action ?? ForecastAction.ignore),
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.peg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.inkSoft),
            ],
          ),
        ),
      ),
    );
  }
}

String _actionText(ForecastAction action) {
  switch (action) {
    case ForecastAction.ignore:
      return 'If rain is coming: do nothing';
    case ForecastAction.keepIn:
      return 'If rain is coming: keep wet clothes inside';
    case ForecastAction.bringIn:
      return 'If rain is coming: bring the rack in';
  }
}
