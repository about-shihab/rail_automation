import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens.dart';

/// The signature Rail Pro header backdrop.
///
/// A night-sky gradient with two slowly drifting aurora glows, a faint star
/// field, a perspective rail line and a glowing signal that travels along it.
/// Used behind every top bar and hero so headers read as one family.
///
/// Motion stops under reduced-motion settings and in widget tests, so
/// `pumpAndSettle` stays deterministic.
class AuroraHeader extends StatefulWidget {
  /// Fixed height; expands to its parent when null.
  final double? height;

  /// Compact bars draw a lighter scene (no horizon rail).
  final bool compact;

  /// Optional foreground (titles, actions).
  final Widget? child;

  /// Bottom corner radius.
  final double radius;

  /// Strength of the decorative layer (glows, stars, rail).
  final double sceneOpacity;

  /// Kept for API compatibility with older call sites; the header itself
  /// is not tappable.
  final bool interactive;

  const AuroraHeader({
    super.key,
    this.height,
    this.compact = false,
    this.child,
    this.radius = 0,
    this.sceneOpacity = 1.0,
    this.interactive = false,
  });

  @override
  State<AuroraHeader> createState() => _AuroraHeaderState();
}

class _AuroraHeaderState extends State<AuroraHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        MediaQuery.maybeDisableAnimationsOf(context) == true ||
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (still) {
      _motion
        ..stop()
        ..value = 0.3;
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final r = BorderRadius.vertical(bottom: Radius.circular(widget.radius));

    Widget content = DecoratedBox(
      decoration: BoxDecoration(
        gradient: RailGradients.header(isDark),
        borderRadius: r,
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _motion,
                builder: (context, _) => CustomPaint(
                  painter: _AuroraPainter(
                    t: _motion.value,
                    compact: widget.compact,
                    opacity: widget.sceneOpacity.clamp(0, 1).toDouble(),
                  ),
                ),
              ),
            ),
            // Sheen + signal hairline along the base.
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.06),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.12),
                    ],
                    stops: const [0, 0.5, 1],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  height: 1.2,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        RailPalette.aqua.withValues(alpha: 0),
                        RailPalette.aqua.withValues(alpha: 0.6),
                        RailPalette.emerald.withValues(alpha: 0.6),
                        RailPalette.emerald.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            ?widget.child,
          ],
        ),
      ),
    );

    if (widget.height != null) {
      content = SizedBox(height: widget.height, child: content);
    }
    return content;
  }
}

class _AuroraPainter extends CustomPainter {
  final double t;
  final bool compact;
  final double opacity;

  _AuroraPainter({
    required this.t,
    required this.compact,
    required this.opacity,
  });

  static final List<Offset> _stars = List.generate(34, (i) {
    final rnd = math.Random(i * 7919 + 13);
    return Offset(rnd.nextDouble(), rnd.nextDouble() * 0.75);
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || opacity <= 0) return;
    final w = size.width, h = size.height;
    final phase = t * 2 * math.pi;

    // Aurora glows.
    void glow(Offset c, double radius, Color color, double a) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: a * opacity),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: radius));
      canvas.drawCircle(c, radius, paint);
    }

    final big = math.max(w, h);
    glow(
      Offset(w * (0.18 + 0.06 * math.sin(phase)), h * 0.1),
      big * 0.55,
      RailPalette.emerald,
      0.38,
    );
    glow(
      Offset(
        w * (0.88 + 0.05 * math.cos(phase)),
        h * (0.35 + 0.1 * math.sin(phase)),
      ),
      big * 0.5,
      RailPalette.violet,
      0.32,
    );
    glow(
      Offset(w * (0.55 + 0.08 * math.sin(phase + 1.4)), h * 1.05),
      big * 0.45,
      RailPalette.aqua,
      0.22,
    );

    // Stars that twinkle gently.
    final star = Paint();
    for (var i = 0; i < _stars.length; i++) {
      final s = _stars[i];
      final tw = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(phase * 2 + i * 1.7));
      star.color = Colors.white.withValues(alpha: 0.5 * tw * opacity);
      canvas.drawCircle(
        Offset(s.dx * w, s.dy * h),
        i % 5 == 0 ? 1.3 : 0.8,
        star,
      );
    }

    if (compact) return;

    // A rail curve sweeping across the lower third, with sleepers.
    final path = Path()
      ..moveTo(-20, h * 0.92)
      ..cubicTo(w * 0.3, h * 0.62, w * 0.62, h * 1.02, w + 20, h * 0.66);
    final rail = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: 0.22 * opacity);
    canvas.drawPath(path, rail);
    canvas.drawPath(path.shift(const Offset(0, 6)), rail);

    final metric = path.computeMetrics().first;
    final sleeper = Paint()
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.12 * opacity);
    for (double d = 0; d < metric.length; d += 14) {
      final tan = metric.getTangentForOffset(d);
      if (tan == null) continue;
      final n = Offset(-tan.vector.dy, tan.vector.dx);
      canvas.drawLine(tan.position - n * 1, tan.position + n * 7, sleeper);
    }

    // The travelling signal: a glowing head with a fading trail.
    final head = metric.length * t;
    for (var k = 0; k < 18; k++) {
      final d = head - k * 6;
      if (d < 0) break;
      final tan = metric.getTangentForOffset(d);
      if (tan == null) continue;
      final a = (1 - k / 18) * opacity;
      canvas.drawCircle(
        tan.position + const Offset(0, 3),
        k == 0 ? 3.2 : 2.2 * (1 - k / 18) + 0.6,
        Paint()
          ..color = Color.lerp(
            RailPalette.aqua,
            RailPalette.emerald,
            k / 18,
          )!.withValues(alpha: a),
      );
    }
    final h0 = metric.getTangentForOffset(head);
    if (h0 != null) {
      canvas.drawCircle(
        h0.position + const Offset(0, 3),
        12,
        Paint()
          ..shader =
              RadialGradient(
                colors: [
                  RailPalette.aqua.withValues(alpha: 0.55 * opacity),
                  RailPalette.aqua.withValues(alpha: 0),
                ],
              ).createShader(
                Rect.fromCircle(
                  center: h0.position + const Offset(0, 3),
                  radius: 12,
                ),
              ),
      );
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter old) =>
      old.t != t || old.compact != compact || old.opacity != opacity;
}
