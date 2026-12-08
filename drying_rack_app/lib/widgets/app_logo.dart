import 'package:flutter/material.dart';

import '../theme.dart';

// logo from assets/logo.png, shows an icon instead if it's missing
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.26);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: radius,
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          'assets/logo.png',
          fit: BoxFit.cover,
          semanticLabel: 'Smart Drying Rack logo',
          errorBuilder: (context, error, stackTrace) => ColoredBox(
            color: AppColors.peg,
            child: Icon(
              Icons.dry_cleaning,
              color: Colors.white,
              size: size * 0.6,
            ),
          ),
        ),
      ),
    );
  }
}
