import 'package:flutter/material.dart';

import '../theme.dart';
import 'app_logo.dart';

// 4 steps, used in settings and the help sheet
class HowItWorks extends StatelessWidget {
  const HowItWorks({super.key});

  static const _steps = [
    _Step(
      'Hang wet clothes',
      'The rack feels the weight and swings out into the sun.',
    ),
    _Step(
      'It comes in to weigh',
      'Wet clothes get lighter as they dry. The scale only works with the '
          'rack inside, so at every check it comes in for about 10 seconds, '
          'weighs the clothes and goes back out. Set how often in Settings.',
    ),
    _Step(
      'Dry? It stays in',
      'When the weight stops going down for 2 checks in a row, the rack stays '
          'in and your phone gets a message.',
    ),
    _Step(
      'Rain, cold, or rain coming',
      'The rack comes in early and the fan keeps drying the clothes inside.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        for (var i = 0; i < _steps.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == _steps.length - 1 ? 0 : 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.pegSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.peg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _steps[i].title,
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _steps[i].text,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Step {
  const _Step(this.title, this.text);

  final String title;
  final String text;
}

// help sheet (? button)
class HelpSheet extends StatelessWidget {
  const HelpSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const AppLogo(size: 56),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'How your rack works',
                    style: textTheme.titleLarge?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const HowItWorks(),
            const SizedBox(height: 20),
            Text(
              'You can also move the rack yourself on the Home tab. This '
                  'turns off automatic mode until you turn it back on.',
              style: textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}
