import 'package:flutter/material.dart';

import '../config.dart';
import '../rack_status.dart';
import '../theme.dart';
import '../widgets/how_it_works.dart';
import '../widgets/section_card.dart';

// settings are saved in blynk so the board gets them back after a restart
class SettingsTab extends StatefulWidget {
  const SettingsTab({
    super.key,
    required this.status,
    required this.available,
    required this.busy,
    required this.online,
    required this.updatedAt,
    required this.onFanModeChanged,
    required this.onColdLimitChanged,
    required this.onCheckIntervalChanged,
    required this.onHangWeightChanged,
    required this.onZeroScale,
  });

  final RackStatus? status;
  final bool available;
  final bool busy;
  final bool? online;
  final DateTime? updatedAt;
  final ValueChanged<FanMode> onFanModeChanged;
  final ValueChanged<double> onColdLimitChanged;
  final ValueChanged<int> onCheckIntervalChanged;
  final ValueChanged<double> onHangWeightChanged;
  final VoidCallback onZeroScale;

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  static const _coldMin = 15.0;
  static const _coldMax = 35.0;
  static const _coldDefault = 24.0;
  static const _hangMin = 10.0;
  static const _hangMax = 100.0;
  static const _hangDefault = 20.0;

  // 30 min for real clothes, 15 s or 30 s for the demo
  static const _checkChoices = [15, 30, 300, 600, 1800];

  // slider values while dragging, only sent when released (saves messages)
  double? _coldDraft;
  double? _hangDraft;

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final enabled = widget.available && status != null && !widget.busy;
    final textTheme = Theme.of(context).textTheme;
    final hint = textTheme.bodySmall?.copyWith(color: AppColors.inkSoft);
    final strong = textTheme.titleSmall?.copyWith(
      color: AppColors.ink,
      fontWeight: FontWeight.w700,
    );

    final fanMode = status?.fanMode ?? FanMode.auto;
    final coldLimit = status?.coldLimit ?? 0.0;
    final coldOn = coldLimit > 0;
    final coldValue =
        (_coldDraft ?? coldLimit).clamp(_coldMin, _coldMax).toDouble();
    final checkSeconds = status?.checkSeconds;
    final hangValue = (_hangDraft ?? status?.hangWeight ?? _hangDefault)
        .clamp(_hangMin, _hangMax)
        .toDouble();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Text(
          'Settings',
          style: textTheme.headlineSmall?.copyWith(
            color: AppColors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Changes are saved right away.',
          style: textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft),
        ),
        if (!widget.available) ...[
          const SizedBox(height: 16),
          const NoticeBox(
            icon: Icons.error_outline,
            text: 'Add the V6 to V13 datastreams in Blynk, then pull down to '
                'refresh.',
            color: AppColors.alert,
            background: AppColors.alertSoft,
          ),
        ],
        const SizedBox(height: 16),
        SectionCard(
          title: 'Drying checks',
          icon: Icons.monitor_weight_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Weigh the clothes every', style: strong)),
                  // value that isn't one of the chips
                  if (checkSeconds != null &&
                      !_checkChoices.contains(checkSeconds))
                    Text(checkIntervalText(checkSeconds), style: strong),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final seconds in _checkChoices)
                    ChoiceChip(
                      label: Text(checkIntervalText(seconds)),
                      selected: seconds == checkSeconds,
                      showCheckmark: false,
                      onSelected: enabled
                          ? (_) => widget.onCheckIntervalChanged(seconds)
                          : null,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'The rack stays out for this long, then comes in for about 10 '
                    'seconds to weigh the clothes. They are dry when the weight '
                    'stays the same for 2 checks in a row. Use 30 min for real '
                    'clothes, 15 s or 30 s for the demo.',
                style: hint,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Weight sensor',
          icon: Icons.scale_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Counts as clothes from', style: strong)),
                  Text('${hangValue.round()} g', style: strong),
                ],
              ),
              Slider(
                value: hangValue,
                min: _hangMin,
                max: _hangMax,
                divisions: 18,
                label: '${hangValue.round()} g',
                onChanged: enabled
                    ? (value) => setState(() => _hangDraft = value)
                    : null,
                onChangeEnd: enabled
                    ? (value) {
                        setState(() => _hangDraft = null);
                        widget.onHangWeightChanged(value.roundToDouble());
                      }
                    : null,
              ),
              Text(
                'The rack only goes out when the weight is at least this '
                    'much. Set it a bit lower than your wet clothes.',
                style: hint,
              ),
              const Divider(height: 28),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Zero the scale', style: strong),
                        const SizedBox(height: 2),
                        Text(
                          "Press this when the rack is empty but doesn't show "
                              "0 g.",
                          style: hint,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: enabled ? widget.onZeroScale : null,
                    icon: const Icon(Icons.exposure_zero),
                    label: const Text('Zero'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Fan',
          icon: Icons.air,
          child: Column(
            children: [
              ChoiceTile(
                icon: Icons.autorenew,
                title: 'Automatic',
                text: 'Turns on when wet clothes are inside, to keep them '
                    'drying.',
                selected: fanMode == FanMode.auto,
                onTap: enabled
                    ? () => widget.onFanModeChanged(FanMode.auto)
                    : null,
              ),
              ChoiceTile(
                icon: Icons.toggle_on,
                title: 'Always on',
                text: 'Stays on until you change it.',
                selected: fanMode == FanMode.on,
                onTap:
                    enabled ? () => widget.onFanModeChanged(FanMode.on) : null,
              ),
              ChoiceTile(
                icon: Icons.toggle_off,
                title: 'Always off',
                text: 'Stays off until you change it.',
                selected: fanMode == FanMode.off,
                onTap:
                    enabled ? () => widget.onFanModeChanged(FanMode.off) : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Cold weather',
          icon: Icons.ac_unit,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Bring the rack in when it gets cold', style: strong),
                subtitle:
                    Text(coldOn ? 'Below ${coldValue.round()} °C' : 'Off'),
                value: coldOn,
                onChanged: enabled
                    ? (on) => widget.onColdLimitChanged(on ? _coldDefault : 0)
                    : null,
              ),
              if (coldOn)
                Slider(
                  value: coldValue,
                  min: _coldMin,
                  max: _coldMax,
                  divisions: 20,
                  label: '${coldValue.round()} °C',
                  onChanged: enabled
                      ? (value) => setState(() => _coldDraft = value)
                      : null,
                  onChangeEnd: enabled
                      ? (value) {
                          setState(() => _coldDraft = null);
                          widget.onColdLimitChanged(value.roundToDouble());
                        }
                      : null,
                ),
              Text(
                'Cold air usually means evening or a storm is coming, and '
                    'clothes dry slowly.',
                style: hint,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionCard(
          title: 'How it works',
          icon: Icons.lightbulb_outline,
          child: HowItWorks(),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'About this rack',
          icon: Icons.info_outline,
          child: Column(
            children: [
              InfoRow(label: 'Connection', value: _onlineText(widget.online)),
              InfoRow(label: 'Last update', value: _timeText(widget.updatedAt)),
              const InfoRow(label: 'Blynk server', value: blynkServer),
              const InfoRow(label: 'Weather for', value: weatherPlace),
            ],
          ),
        ),
      ],
    );
  }
}

String _onlineText(bool? online) {
  if (online == null) return 'Checking…';
  return online ? 'Online' : 'Offline';
}

String _timeText(DateTime? time) {
  if (time == null) return '--';
  String twoDigits(int n) => n.toString().padLeft(2, '0');
  return '${twoDigits(time.hour)}:${twoDigits(time.minute)}:'
      '${twoDigits(time.second)}';
}
