import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:PiliPlus/windows_ui/foundation/windows_neo_theme.dart';
import 'package:PiliPlus/windows_ui/motion/windows_neo_motion.dart';
import 'package:material_ui/material_ui.dart';

/// Celadon Liquid-Glass surface inspired by `zakisheriff/Liquid-Glass` and
/// `shadcn/ui`: combines a soft backdrop blur with a 1px specular top-left
/// porcelain bevel and a subtle warm harvest-gold bottom-right refraction edge.
class WindowsNeoShuLiquidGlass extends StatelessWidget {
  const WindowsNeoShuLiquidGlass({
    super.key,
    required this.child,
    this.borderRadius,
    this.blurSigma = 14,
    this.surfaceOpacity,
    this.padding,
  });

  final Widget child;
  final BorderRadius? borderRadius;
  final double blurSigma;
  final double? surfaceOpacity;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final tokens = context.windowsNeo;
    final dark = tokens.isDarkSurface;
    final radius = borderRadius ?? tokens.cardRadius;
    final enableBlur =
        blurSigma > 0 &&
        !context.windowsNeoReduceMotion &&
        tokens.depth != WindowsNeoThemeDepth.minimal;
    final fillAlpha = surfaceOpacity ?? (dark ? 0.78 : 0.84);

    final inner = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: dark ? 0.14 : 0.62),
            tokens.surface.withValues(alpha: fillAlpha),
            Color.alphaBlend(
              tokens.secondaryAccent.withValues(alpha: dark ? 0.08 : 0.06),
              tokens.surface,
            ).withValues(alpha: fillAlpha),
          ],
          stops: const [0.0, 0.24, 1.0],
        ),
        border: Border.all(
          color: dark
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.78),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: tokens.accent.withValues(alpha: dark ? 0.10 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );

    if (!enableBlur) {
      return ClipRRect(borderRadius: radius, child: inner);
    }

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: inner,
      ),
    );
  }
}

/// Flowing jade-gold-lapis hairline border beam inspired by `magicui` Border
/// Beam and `emilkowalski/skills` motion discipline. Only animates while
/// [active] is true so idle cards consume zero GPU/CPU cycles.
class WindowsNeoShuBorderBeam extends StatefulWidget {
  const WindowsNeoShuBorderBeam({
    super.key,
    required this.active,
    required this.borderRadius,
    this.strokeWidth = 1.6,
  });

  final bool active;
  final BorderRadius borderRadius;
  final double strokeWidth;

  @override
  State<WindowsNeoShuBorderBeam> createState() =>
      _WindowsNeoShuBorderBeamState();
}

class _WindowsNeoShuBorderBeamState extends State<WindowsNeoShuBorderBeam>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant WindowsNeoShuBorderBeam oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final reduce = context.windowsNeoReduceMotion;
    if (widget.active && !reduce) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.windowsNeo;
    return IgnorePointer(
      child: AnimatedOpacity(
        duration: context.windowsNeoDuration(tokens.motionFast),
        curve: Curves.easeOutCubic,
        opacity: widget.active ? 1.0 : 0.0,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: _ShuBorderBeamPainter(
              progress: _controller.value,
              borderRadius: widget.borderRadius,
              strokeWidth: widget.strokeWidth,
              jade: tokens.accent,
              gold: tokens.secondaryAccent,
              lapis: tokens.tertiaryAccent,
            ),
          ),
        ),
      ),
    );
  }
}

class _ShuBorderBeamPainter extends CustomPainter {
  const _ShuBorderBeamPainter({
    required this.progress,
    required this.borderRadius,
    required this.strokeWidth,
    required this.jade,
    required this.gold,
    required this.lapis,
  });

  final double progress;
  final BorderRadius borderRadius;
  final double strokeWidth;
  final Color jade;
  final Color gold;
  final Color lapis;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect.deflate(strokeWidth / 2));
    final startAngle = progress * math.pi * 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        transform: GradientRotation(startAngle),
        colors: [
          Colors.transparent,
          lapis.withValues(alpha: 0.45),
          jade.withValues(alpha: 0.92),
          gold.withValues(alpha: 0.95),
          Colors.transparent,
        ],
        stops: const [0.0, 0.14, 0.28, 0.42, 0.56],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _ShuBorderBeamPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.jade != jade ||
      oldDelegate.gold != gold ||
      oldDelegate.lapis != lapis ||
      oldDelegate.borderRadius != borderRadius;
}

/// Restrained sakuga-inspired tactile click burst (`aura-clash-ui` /
/// `sakuga-vfx`): silent at rest, emits a brief 260ms celadon water-ripple ring
/// and four delicate golden rice-awn flecks on click.
class WindowsNeoShuSakugaBurst extends StatefulWidget {
  const WindowsNeoShuSakugaBurst({
    super.key,
    required this.burstNonce,
    this.origin,
  });

  final int burstNonce;
  final Offset? origin;

  @override
  State<WindowsNeoShuSakugaBurst> createState() =>
      _WindowsNeoShuSakugaBurstState();
}

class _WindowsNeoShuSakugaBurstState extends State<WindowsNeoShuSakugaBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  @override
  void didUpdateWidget(covariant WindowsNeoShuSakugaBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.burstNonce != widget.burstNonce &&
        widget.burstNonce > 0 &&
        !context.windowsNeoReduceMotion) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.windowsNeo;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.value <= 0 || _controller.value >= 1) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            painter: _ShuSakugaBurstPainter(
              t: Curves.easeOutCubic.transform(_controller.value),
              origin: widget.origin,
              jade: tokens.accent,
              gold: tokens.secondaryAccent,
            ),
          );
        },
      ),
    );
  }
}

class _ShuSakugaBurstPainter extends CustomPainter {
  const _ShuSakugaBurstPainter({
    required this.t,
    required this.origin,
    required this.jade,
    required this.gold,
  });

  final double t;
  final Offset? origin;
  final Color jade;
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final center = origin ?? Offset(size.width / 2, size.height / 2);
    final fade = (1.0 - t).clamp(0.0, 1.0);
    final ringPaint = Paint()
      ..color = jade.withValues(alpha: 0.42 * fade)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * (1 - t * 0.4);
    canvas.drawCircle(center, 10 + t * 44, ringPaint);

    final innerRing = Paint()
      ..color = gold.withValues(alpha: 0.34 * fade)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, 4 + t * 26, innerRing);

    final fleckPaint = Paint()
      ..color = gold.withValues(alpha: 0.85 * fade)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8;

    const angles = <double>[-0.75, -2.35, 0.65, 2.45];
    for (var i = 0; i < angles.length; i++) {
      final a = angles[i];
      final dist = 10 + t * (28 + (i.isEven ? 10 : 4));
      final p1 = Offset(
        center.dx + math.cos(a) * dist,
        center.dy + math.sin(a) * dist,
      );
      final p2 = Offset(
        center.dx + math.cos(a) * (dist + 6 * fade),
        center.dy + math.sin(a) * (dist + 6 * fade),
      );
      canvas.drawLine(p1, p2, fleckPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ShuSakugaBurstPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.origin != origin ||
      oldDelegate.jade != jade ||
      oldDelegate.gold != gold;
}

/// Paints Song-dynasty Da Huang terraced rice-field contour curves, delicate
/// paddy water ripples, and drifting golden rice-awn flecks onto the workspace
/// backdrop (`serenity-ui` ambient canvas language).
void paintShuTerraceBackdrop(
  Canvas canvas,
  Size size, {
  required Color jadeColor,
  required Color goldColor,
  required Color lapisColor,
}) {
  final terracePaint = Paint()
    ..color = jadeColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.05;

  // Flowing Da Huang terraced rice-field contour lines in the lower-right field
  for (var i = 0; i < 5; i++) {
    final baseY = size.height * (0.64 + i * 0.068);
    final path = Path()
      ..moveTo(size.width * 0.42, baseY + 18)
      ..cubicTo(
        size.width * 0.58,
        baseY - 16 - i * 4,
        size.width * 0.78,
        baseY + 22,
        size.width + 12,
        baseY - 10,
      );
    canvas.drawPath(path, terracePaint);
  }

  // Concentric water-paddy ripples (水田涟漪)
  final rippleCenter = Offset(size.width * 0.84, size.height * 0.28);
  final ripplePaint = Paint()
    ..color = lapisColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.9;
  for (var r = 1; r <= 3; r++) {
    canvas.drawOval(
      Rect.fromCenter(
        center: rippleCenter,
        width: 84.0 * r,
        height: 36.0 * r,
      ),
      ripplePaint,
    );
  }

  // Delicate golden rice-awn flecks (稻芒金点)
  final fleckPaint = Paint()
    ..color = goldColor
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 1.6;
  const flecks = <(double, double, double)>[
    (0.62, 0.22, -0.35),
    (0.71, 0.36, -0.50),
    (0.88, 0.52, -0.25),
    (0.76, 0.68, -0.45),
    (0.92, 0.18, -0.60),
    (0.55, 0.78, -0.30),
  ];
  for (final (fx, fy, angle) in flecks) {
    final p = Offset(size.width * fx, size.height * fy);
    canvas.drawLine(
      p,
      Offset(p.dx + math.cos(angle) * 9, p.dy + math.sin(angle) * 9),
      fleckPaint,
    );
  }
}
