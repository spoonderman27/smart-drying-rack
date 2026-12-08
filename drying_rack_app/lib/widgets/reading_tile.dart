import 'package:flutter/material.dart';

import '../theme.dart';

// sensor tile
class ReadingTile extends StatelessWidget {
  const ReadingTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.unit,
    this.note,
    this.footer,
    this.color = AppColors.peg,
    this.background = AppColors.pegSoft,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? unit;
  final String? note;
  final Widget? footer;
  final Color color;
  final Color background;

  // highlight (eg fan running)
  final bool active;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final unitText = unit;
    final noteText = note;
    final extra = footer;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: active ? background : AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: active ? color : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: active ? AppColors.card : background,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelLarge?.copyWith(
                    color: AppColors.inkSoft,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // shrink long numbers instead of overflowing
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: textTheme.headlineMedium?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (unitText != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    unitText,
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.inkSoft,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (noteText != null) ...[
            const SizedBox(height: 2),
            Text(
              noteText,
              style: textTheme.bodySmall?.copyWith(color: AppColors.inkSoft),
            ),
          ],
          if (extra != null) ...[
            const SizedBox(height: 10),
            extra,
          ],
        ],
      ),
    );
  }
}
