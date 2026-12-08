import 'package:flutter/material.dart';

import '../rack_status.dart';
import '../theme.dart';

// top card on home: sky, shelter and clothes. the clothes move under the
// shelter when the rack comes in, the sky changes with the weather
class SkyPanel extends StatelessWidget {
  const SkyPanel({super.key, required this.status});

  final RackStatus? status;

  @override
  Widget build(BuildContext context) {
    final current = status;
    final phase = current?.phase ?? RackPhase.noData;
    final look = _Look.forPhase(phase);
    final textTheme = Theme.of(context).textTheme;
    final steady = current?.steadyChecks;
    final needed = current?.checksToDry;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeInOut,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: look.sky,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 150,
            child: _Scene(
              look: look,
              phase: phase,
              isOut: current?.isOut ?? false,
              fanOn: current?.fanOn ?? false,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _title(phase),
                  style: textTheme.headlineMedium?.copyWith(
                    color: look.text,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _detail(phase, current),
                  style: textTheme.bodyLarge?.copyWith(color: look.textSoft),
                ),
                if (current != null) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _StatusChip(
                        look: look,
                        icon: current.autoMode == false
                            ? Icons.pan_tool_outlined
                            : Icons.autorenew,
                        label: current.autoMode == false ? 'Manual' : 'Automatic',
                      ),
                      _StatusChip(
                        look: look,
                        icon: current.isOut ? Icons.wb_sunny_outlined : Icons.roofing,
                        label: current.isOut ? 'Rack outside' : 'Rack inside',
                      ),
                      if (current.fanOn)
                        _StatusChip(look: look, icon: Icons.air, label: 'Fan on'),
                    ],
                  ),
                ],
                if (steady != null && needed != null && needed > 0) ...[
                  const SizedBox(height: 12),
                  _DryingMeter(
                    look: look,
                    steady: steady,
                    needed: needed > 6 ? 6 : needed,
                    seconds: current?.checkSeconds,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _title(RackPhase phase) {
  switch (phase) {
    case RackPhase.noData:
      return 'Waiting for the rack';
    case RackPhase.raining:
      return 'Raining';
    case RackPhase.forecast:
      return 'Rain coming soon';
    case RackPhase.cold:
      return 'Getting cold';
    case RackPhase.drying:
      return 'Drying outside';
    case RackPhase.dry:
      return 'Clothes are dry';
    case RackPhase.empty:
      return 'Rack is empty';
    case RackPhase.manual:
      return 'Manual mode';
    case RackPhase.weighing:
      return 'Weighing the clothes';
    case RackPhase.rackIn:
      return 'Rack is inside';
  }
}

String _detail(RackPhase phase, RackStatus? status) {
  final fanOn = status?.fanOn ?? false;

  switch (phase) {
    case RackPhase.noData:
      return 'No data from the rack yet. Is it switched on?';
    case RackPhase.raining:
      return fanOn
          ? 'The rack is inside and the fan is drying your clothes.'
          : 'The rack is inside, so your clothes stay dry.';
    case RackPhase.forecast:
      const why = 'Rain is coming soon, so the rack stays inside.';
      return fanOn ? '$why The fan is drying your clothes.' : why;
    case RackPhase.cold:
      final limit = status?.coldLimit ?? 0;
      final reason = limit > 0
          ? "It's below ${limit.round()} °C, so the rack came inside."
          : 'It got cold, so the rack came inside.';
      return fanOn ? '$reason The fan is drying your clothes.' : reason;
    case RackPhase.drying:
      final every = status?.checkSeconds;
      return every == null
          ? 'Your clothes are out in the sun.'
          : 'Your clothes are out in the sun. The rack comes in to weigh them '
              'every ${checkIntervalText(every)}.';
    case RackPhase.dry:
      return 'The weight stopped going down, so the rack stays inside. Hang '
          'more wet clothes to send it out again.';
    case RackPhase.empty:
      final hang = status?.hangWeight;
      return hang == null
          ? 'Hang wet clothes and the rack will go out by itself.'
          : 'Hang wet clothes (${hang.round()} g or more) and the rack will '
              'go out by itself.';
    case RackPhase.manual:
      final where =
          (status?.isOut ?? false) ? 'The rack is outside.' : 'The rack is '
              'inside.';
      return fanOn
          ? '$where The fan is on. Turn on Automatic mode to let it move by '
              'itself.'
          : '$where Turn on Automatic mode to let it move by itself.';
    case RackPhase.weighing:
      return 'The scale only works with the rack inside, so it came in for '
          'about 10 seconds. It goes back out if the clothes are still wet.';
    case RackPhase.rackIn:
      return fanOn
          ? 'The clothes are still drying, so the fan is on.'
          : 'The clothes are still drying.';
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.look,
    required this.icon,
    required this.label,
  });

  final _Look look;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: look.chip,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: look.text),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: look.text,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

// drying progress: 1 bar per check, filled while the weight stays the same
class _DryingMeter extends StatelessWidget {
  const _DryingMeter({
    required this.look,
    required this.steady,
    required this.needed,
    required this.seconds,
  });

  final _Look look;
  final int steady;
  final int needed;
  final int? seconds;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final every = seconds;
    final heading = every == null
        ? 'Checking the weight'
        : 'Checking the weight every ${checkIntervalText(every)}';
    final caption = steady == 0
        ? 'Dry when the weight stays the same for $needed checks in a row.'
        : 'Weight stayed the same: $steady of $needed checks';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: look.chip,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.timer_outlined, size: 18, color: look.text),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  heading,
                  style: textTheme.labelLarge?.copyWith(
                    color: look.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < needed; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    height: 8,
                    decoration: BoxDecoration(
                      color: i < steady ? look.accent : look.track,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            caption,
            style: textTheme.bodySmall?.copyWith(color: look.textSoft),
          ),
        ],
      ),
    );
  }
}

class _Scene extends StatelessWidget {
  const _Scene({
    required this.look,
    required this.phase,
    required this.isOut,
    required this.fanOn,
  });

  final _Look look;
  final RackPhase phase;
  final bool isOut;
  final bool fanOn;

  static const _lineTop = 64.0;

  @override
  Widget build(BuildContext context) {
    final nothingHanging =
        phase == RackPhase.empty || phase == RackPhase.noData;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final shelterWidth = width * 0.34;

        return Stack(
          children: [
            if (look.sun)
              Positioned(
                top: 20,
                right: 26,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(
                    color: AppColors.sun,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            // rain forecast, not raining yet
            if (look.cloud)
              const Positioned(
                top: 12,
                right: 20,
                child: Icon(Icons.cloud, size: 64, color: Color(0xE6FFFFFF)),
              ),
            // rain only outside the shelter
            if (phase == RackPhase.raining)
              Positioned(
                left: shelterWidth,
                top: 0,
                right: 0,
                bottom: 0,
                child: const _Rain(color: Color(0x99FFFFFF)),
              ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: shelterWidth,
              child: CustomPaint(
                painter: _ShelterPainter(color: look.shelter),
              ),
            ),
            Positioned(
              left: 12,
              right: 16,
              top: _lineTop,
              child: Container(height: 2, color: look.line),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeInOutCubic,
              left: isOut ? width * 0.56 : 20,
              top: _lineTop - 8,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    nothingHanging ? Icons.checkroom : Icons.dry_cleaning,
                    size: 58,
                    color: look.clothes,
                  ),
                  if (fanOn && !isOut)
                    Icon(Icons.air, size: 26, color: look.textSoft),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// roof + wall
class _ShelterPainter extends CustomPainter {
  const _ShelterPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;

    final roof = Path()
      ..moveTo(0, 26)
      ..lineTo(size.width, 46)
      ..lineTo(size.width, 56)
      ..lineTo(0, 38)
      ..close();
    canvas.drawPath(roof, paint);
    canvas.drawRect(Rect.fromLTWH(0, 32, 10, size.height - 32), paint);
  }

  @override
  bool shouldRepaint(covariant _ShelterPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _Rain extends StatefulWidget {
  const _Rain({required this.color});

  final Color color;

  @override
  State<_Rain> createState() => _RainState();
}

class _RainState extends State<_Rain> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // no animation if the phone has reduce animations on
    if (MediaQuery.of(context).disableAnimations) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _RainPainter(progress: _controller, color: widget.color),
    );
  }
}

class _RainPainter extends CustomPainter {
  _RainPainter({required this.progress, required this.color})
      : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  static const _drops = 26;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < _drops; i++) {
      // fixed positions (not random) so the drops don't jump on rebuild
      final x = (i * 37 % 100) / 100 * size.width;
      final offset = (i * 0.137) % 1.0;
      final y = ((progress.value + offset) % 1.0) * (size.height + 24) - 12;
      canvas.drawLine(Offset(x, y), Offset(x - 3, y + 11), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RainPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _Look {
  const _Look({
    required this.sky,
    required this.text,
    required this.textSoft,
    required this.shelter,
    required this.line,
    required this.clothes,
    this.accent = AppColors.peg,
    this.dark = false,
    this.sun = false,
    this.cloud = false,
  });

  final List<Color> sky;
  final Color text;
  final Color textSoft;
  final Color shelter;
  final Color line;
  final Color clothes;

  // filled bar colour
  final Color accent;

  // dark sky, white text (rain)
  final bool dark;
  final bool sun;
  final bool cloud;

  // see-through colours on top of the sky
  Color get chip => dark ? const Color(0x26FFFFFF) : const Color(0x141F2D3A);
  Color get track => dark ? const Color(0x4DFFFFFF) : const Color(0x2E1F2D3A);

  static _Look forPhase(RackPhase phase) {
    switch (phase) {
      case RackPhase.raining:
        return _rainy;
      case RackPhase.forecast:
        return _overcast;
      case RackPhase.cold:
        return _cool;
      case RackPhase.drying:
      case RackPhase.weighing:
        return _sunny;
      case RackPhase.dry:
        return _fresh;
      case RackPhase.noData:
      case RackPhase.empty:
      case RackPhase.manual:
      case RackPhase.rackIn:
        return _calm;
    }
  }
}

const _sunny = _Look(
  sky: [Color(0xFF8CC8EC), Color(0xFFDDF0FA)],
  text: AppColors.ink,
  textSoft: Color(0xFF3E5566),
  shelter: Color(0xFF4F6B80),
  line: Color(0xFF5E7686),
  clothes: AppColors.peg,
  sun: true,
);

const _rainy = _Look(
  sky: [Color(0xFF5A6E83), Color(0xFF33465A)],
  text: Colors.white,
  textSoft: Color(0xFFD3DCE5),
  shelter: Color(0xFF1E2A36),
  line: Color(0xFFAEBBC7),
  clothes: Colors.white,
  accent: Colors.white,
  dark: true,
);

const _overcast = _Look(
  sky: [Color(0xFF8E9DAD), Color(0xFFDCE2E8)],
  text: AppColors.ink,
  textSoft: Color(0xFF3B4A58),
  shelter: Color(0xFF2F3E4C),
  line: Color(0xFF66778A),
  clothes: AppColors.peg,
  cloud: true,
);

const _cool = _Look(
  sky: [Color(0xFFB7C6DA), Color(0xFFE8EDF4)],
  text: AppColors.ink,
  textSoft: Color(0xFF44546A),
  shelter: Color(0xFF46576B),
  line: Color(0xFF75859A),
  clothes: AppColors.peg,
);

const _fresh = _Look(
  sky: [Color(0xFFBDE5D1), Color(0xFFECF7F1)],
  text: AppColors.ink,
  textSoft: Color(0xFF3F5A4E),
  shelter: Color(0xFF3E6455),
  line: Color(0xFF5C7A6C),
  clothes: AppColors.fresh,
  accent: AppColors.fresh,
);

const _calm = _Look(
  sky: [Color(0xFFD5E0E8), Color(0xFFF2F5F8)],
  text: AppColors.ink,
  textSoft: AppColors.inkSoft,
  shelter: Color(0xFF5B6976),
  line: Color(0xFF8A97A3),
  clothes: AppColors.peg,
);
