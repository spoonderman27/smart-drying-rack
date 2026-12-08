import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/camera_view.dart';
import '../widgets/section_card.dart';

// camera tab, the stream only runs while this tab is open
class CameraTab extends StatelessWidget {
  const CameraTab({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Text(
          'Live camera',
          style: textTheme.headlineSmall?.copyWith(
            color: AppColors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Watch your clothes on the rack.',
          style: textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft),
        ),
        const SizedBox(height: 16),
        CameraView(url: url),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Good to know',
          icon: Icons.lightbulb_outline,
          child: Column(
            children: [
              const _Tip(
                icon: Icons.wifi,
                text: 'Your phone has to be on the same Wi-Fi or hotspot as '
                    'the rack.',
              ),
              const _Tip(
                icon: Icons.pause_circle_outline,
                text: 'Only one phone can watch at a time. Tap pause so a '
                    'friend can watch.',
              ),
              _Tip(icon: Icons.link, text: url),
            ],
          ),
        ),
      ],
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.inkSoft),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}
