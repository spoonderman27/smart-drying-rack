import 'package:flutter/material.dart';

import '../rack_status.dart';
import '../theme.dart';
import 'section_card.dart';

// inside / outside tiles + auto mode switch
class RackControls extends StatelessWidget {
  const RackControls({
    super.key,
    required this.status,
    required this.busy,
    required this.onAutoModeChanged,
    required this.onBringIn,
    required this.onSendOut,
  });

  final RackStatus? status;
  final bool busy;
  final ValueChanged<bool> onAutoModeChanged;
  final VoidCallback onBringIn;
  final VoidCallback onSendOut;

  @override
  Widget build(BuildContext context) {
    final current = status;
    final autoMode = current?.autoMode ?? true;
    final raining = current?.isRaining ?? false;
    final isOut = current?.isOut ?? false;
    final enabled = current != null && !busy;
    final textTheme = Theme.of(context).textTheme;

    return SectionCard(
      title: 'Move the rack',
      icon: Icons.open_with,
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _PlaceTile(
                    icon: Icons.roofing,
                    title: 'Inside',
                    note: !isOut ? 'Rack is here' : 'Tap to bring it in',
                    here: !isOut,
                    onTap: enabled && isOut ? onBringIn : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _PlaceTile(
                    icon: Icons.wb_sunny_outlined,
                    title: 'Outside',
                    note: isOut
                        ? 'Rack is here'
                        : (raining ? 'Not when raining' : 'Tap to send it out'),
                    here: isOut,
                    onTap: enabled && !isOut && !raining ? onSendOut : null,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: autoMode ? AppColors.pegSoft : AppColors.paper,
              borderRadius: BorderRadius.circular(14),
            ),
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
              secondary: Icon(
                autoMode ? Icons.autorenew : Icons.pan_tool_outlined,
                color: autoMode ? AppColors.peg : AppColors.inkSoft,
              ),
              title: Text(
                'Automatic mode',
                style: textTheme.titleSmall?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                autoMode
                    ? 'The rack moves by itself.'
                    : 'Off. The rack moves only when you tap.',
              ),
              value: autoMode,
              onChanged: enabled ? onAutoModeChanged : null,
            ),
          ),
          if (autoMode && current != null) ...[
            const SizedBox(height: 8),
            Text(
              'If you move the rack yourself, automatic mode turns off.',
              style: textTheme.bodySmall?.copyWith(color: AppColors.inkSoft),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlaceTile extends StatelessWidget {
  const _PlaceTile({
    required this.icon,
    required this.title,
    required this.note,
    required this.here,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String note;

  // rack is here now
  final bool here;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final foreground = here ? Colors.white : AppColors.ink;
    final soft = here ? Colors.white : AppColors.inkSoft;

    return Semantics(
      button: !here,
      selected: here,
      child: Material(
        color: here ? AppColors.peg : AppColors.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: here ? AppColors.peg : AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 30, color: here ? Colors.white : AppColors.peg),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: textTheme.titleMedium?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  note,
                  style: textTheme.bodySmall?.copyWith(color: soft),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
