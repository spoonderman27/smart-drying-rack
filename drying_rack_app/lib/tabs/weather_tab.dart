import 'package:flutter/material.dart';

import '../config.dart';
import '../rack_status.dart';
import '../theme.dart';
import '../weather.dart';
import '../widgets/section_card.dart';

// weather tab
class WeatherTab extends StatelessWidget {
  const WeatherTab({
    super.key,
    required this.report,
    required this.error,
    required this.problem,
    required this.action,
    required this.testRain,
    required this.available,
    required this.busy,
    required this.onRefresh,
    required this.onActionChanged,
    required this.onTestRainChanged,
  });

  final WeatherReport? report;

  // error loading the forecast
  final String? error;

  // error sending it to the board
  final String? problem;

  final ForecastAction? action;
  final bool testRain;
  final bool available;
  final bool busy;
  final VoidCallback onRefresh;
  final ValueChanged<ForecastAction> onActionChanged;
  final ValueChanged<bool> onTestRainChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final selected = action ?? ForecastAction.ignore;
    final canChange = available && !busy;
    final sendProblem = problem;

    void choose(ForecastAction choice) => onActionChanged(choice);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        _NowCard(
          report: report,
          error: error,
          testRain: testRain,
          onRefresh: onRefresh,
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'When rain is coming',
          icon: Icons.umbrella_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'What should the rack do?',
                style: textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft),
              ),
              const SizedBox(height: 12),
              ChoiceTile(
                icon: Icons.visibility_outlined,
                title: 'Do nothing',
                text: 'Only show the forecast. The rain sensor still brings '
                    'the rack in when it really rains.',
                selected: selected == ForecastAction.ignore,
                onTap: canChange ? () => choose(ForecastAction.ignore) : null,
              ),
              ChoiceTile(
                icon: Icons.do_not_disturb_on_outlined,
                title: 'Keep wet clothes inside',
                text: "Wet clothes won't go out. If they're already out, they "
                    "stay out until it really rains.",
                selected: selected == ForecastAction.keepIn,
                onTap: canChange ? () => choose(ForecastAction.keepIn) : null,
              ),
              ChoiceTile(
                icon: Icons.roofing,
                title: 'Bring the rack in',
                text: 'The rack comes in right away, and goes back out when '
                    'the rain chance drops.',
                selected: selected == ForecastAction.bringIn,
                onTap: canChange ? () => choose(ForecastAction.bringIn) : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Test it',
          icon: Icons.science_outlined,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Pretend rain is coming',
              style: textTheme.titleSmall?.copyWith(
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: const Text(
              'For the demo. Turns off when you close the app.',
            ),
            value: testRain,
            onChanged: canChange ? onTestRainChanged : null,
          ),
        ),
        if (!available) ...[
          const SizedBox(height: 16),
          const NoticeBox(
            icon: Icons.error_outline,
            text: 'Add the V10 and V11 datastreams in Blynk so the forecast '
                'can move the rack.',
            color: AppColors.alert,
            background: AppColors.alertSoft,
          ),
        ] else if (sendProblem != null) ...[
          const SizedBox(height: 16),
          NoticeBox(
            icon: Icons.error_outline,
            text: sendProblem,
            color: AppColors.alert,
            background: AppColors.alertSoft,
          ),
        ],
      ],
    );
  }
}

// weather now + rain chance bar
class _NowCard extends StatelessWidget {
  const _NowCard({
    required this.report,
    required this.error,
    required this.testRain,
    required this.onRefresh,
  });

  final WeatherReport? report;
  final String? error;
  final bool testRain;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final current = report;
    final problem = error;

    if (current == null) {
      return SectionCard(
        title: 'Weather in $weatherPlace',
        icon: Icons.cloud_outlined,
        child: Row(
          children: [
            Expanded(
              child: Text(
                problem ?? 'Getting the forecast…',
                style: textTheme.bodyMedium?.copyWith(
                  color: problem == null ? AppColors.inkSoft : AppColors.alert,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      );
    }

    final temperature = current.temperature;
    final rainExpected = testRain || current.isRainExpected(rainChanceLimit);
    final time = current.fetchedAt;
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final updated = 'Updated ${twoDigits(time.hour)}:${twoDigits(time.minute)}';

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      weatherPlace,
                      style: textTheme.labelLarge?.copyWith(
                        color: AppColors.inkSoft,
                      ),
                    ),
                    Text(
                      temperature == null
                          ? '-- °C'
                          : '${temperature.round()} °C',
                      style: textTheme.displaySmall?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      current.description,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.waterSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  weatherIcon(current.code),
                  size: 40,
                  color: AppColors.water,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Chance of rain, next $rainLookAheadHours hours',
                  style: textTheme.labelLarge?.copyWith(
                    color: AppColors.inkSoft,
                  ),
                ),
              ),
              Text(
                '${current.rainChance}%',
                style: textTheme.titleMedium?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: current.rainChance / 100,
            minHeight: 10,
            borderRadius: BorderRadius.circular(5),
            backgroundColor: AppColors.waterSoft,
            color: current.rainChance >= rainChanceLimit
                ? AppColors.alert
                : AppColors.water,
          ),
          const SizedBox(height: 6),
          Text(
            '$rainChanceLimit% or more = rain is coming',
            style: textTheme.bodySmall?.copyWith(color: AppColors.inkSoft),
          ),
          const SizedBox(height: 14),
          _Verdict(
            rainExpected: rainExpected,
            testRain: testRain,
            rainingNow: current.rainingNow,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  problem == null ? updated : '$updated. $problem',
                  style: textTheme.bodySmall?.copyWith(
                    color: problem == null ? AppColors.inkSoft : AppColors.alert,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// what the board is told
class _Verdict extends StatelessWidget {
  const _Verdict({
    required this.rainExpected,
    required this.testRain,
    required this.rainingNow,
  });

  final bool rainExpected;
  final bool testRain;
  final bool rainingNow;

  @override
  Widget build(BuildContext context) {
    if (testRain) {
      return const NoticeBox(
        icon: Icons.science_outlined,
        text: 'Test mode: the rack thinks rain is coming.',
        color: AppColors.peg,
        background: AppColors.pegSoft,
      );
    }
    if (rainExpected) {
      return NoticeBox(
        icon: Icons.umbrella,
        text: rainingNow
            ? "It's raining in $weatherPlace now."
            : 'Rain is coming soon.',
        color: AppColors.alert,
        background: AppColors.alertSoft,
      );
    }
    return const NoticeBox(
      icon: Icons.wb_sunny_outlined,
      text: 'No rain coming. Good time to dry clothes!',
      color: AppColors.freshDark,
      background: AppColors.freshSoft,
    );
  }
}

IconData weatherIcon(int? code) {
  if (code == null) return Icons.cloud_outlined;
  if (code <= 1) return Icons.wb_sunny;
  if (code == 2) return Icons.filter_drama;
  if (code == 3) return Icons.cloud;
  if (code == 45 || code == 48) return Icons.foggy;
  if (code >= 51 && code <= 57) return Icons.grain;
  if ((code >= 71 && code <= 77) || code == 85 || code == 86) {
    return Icons.ac_unit;
  }
  if (code >= 95) return Icons.thunderstorm;
  return Icons.water_drop;
}
