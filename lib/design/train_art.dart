import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'tokens.dart';

/// Hand-drawn railway artwork for Rail Pro: a locomotive pulling bogie
/// coaches with turning wheels, diesel smoke, lit windows and a headlight,
/// plus the scenes, tracks and departure boards built from it.
///
/// Everything is painted (no image assets), adapts to light/dark, and stops
/// moving under reduced-motion settings and in widget tests so
/// `pumpAndSettle` stays deterministic.

// ─────────────────────────────────────────────────────────────────────────────
// Clock
// ─────────────────────────────────────────────────────────────────────────────

bool _motionFrozen(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) == true ||
    WidgetsBinding.instance.runtimeType.toString().contains('Test');

/// Supplies a continuously increasing time (seconds) to painters without the
/// wrap-around jump of a repeating controller.
mixin _SceneClock<T extends StatefulWidget> on State<T>, TickerProvider {
  final ValueNotifier<double> seconds = ValueNotifier<double>(3.2);
  Ticker? _ticker;
  double _base = 3.2;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_motionFrozen(context)) {
      _ticker?.stop();
    } else {
      _ticker ??= createTicker((elapsed) {
        seconds.value = _base + elapsed.inMicroseconds / 1e6;
      });
      if (!_ticker!.isActive) {
        _base = seconds.value;
        _ticker!.start();
      }
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    seconds.dispose();
    super.dispose();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Train drawing
// ─────────────────────────────────────────────────────────────────────────────

/// Paint scheme for the train.
class TrainLivery {
  final Color body, shade, stripe, roof, window, windowLit, nose;
  const TrainLivery({
    required this.body,
    required this.shade,
    required this.stripe,
    required this.roof,
    required this.window,
    required this.windowLit,
    required this.nose,
  });

  /// Deep emerald coaches with a signal-red band (the national colours).
  static const national = TrainLivery(
    body: Color(0xFF10845F),
    shade: Color(0xFF0A5E44),
    stripe: Color(0xFFE5394F),
    roof: Color(0xFF1E293B),
    window: Color(0xFF0D1B2A),
    windowLit: Color(0xFFFDE68A),
    nose: Color(0xFFF5B83D),
  );

  /// Pale silhouette for use on dark brand panels.
  static const ghost = TrainLivery(
    body: Color(0xFFE6FFF6),
    shade: Color(0xFFB8E8D8),
    stripe: Color(0xFF22D3EE),
    roof: Color(0xFF8FB3AA),
    window: Color(0xFF0B3B4A),
    windowLit: Color(0xFFFDE68A),
    nose: Color(0xFFF5B83D),
  );
}

/// Geometry helper for a train measured in "units" (one coach body height).
class TrainGeometry {
  final double unit;
  final int coaches;
  const TrainGeometry(this.unit, this.coaches);

  double get coachLength => unit * 3.1;
  double get gap => unit * 0.14;
  double get locoLength => unit * 2.7;
  double get wheelRadius => unit * 0.17;
  double get length => coaches * (coachLength + gap) + locoLength;

  /// Height from the rail to the roof (without smoke).
  double get height => unit * 1.12 + wheelRadius * 2 + unit * 0.06;
}

/// Paints a train facing right whose rear wheels rest on [railY] at [rearX].
///
/// [wheelTurn] is the wheel angle in radians, [smoke] a 0..1 phase for the
/// exhaust puffs, [lit] switches on window glow and the headlight beam.
void paintTrain(
  Canvas canvas, {
  required double rearX,
  required double railY,
  required TrainGeometry geo,
  TrainLivery livery = TrainLivery.national,
  double wheelTurn = 0,
  double smoke = 0,
  bool lit = false,
  bool headlight = true,
  double opacity = 1,
}) {
  final u = geo.unit;
  final r = geo.wheelRadius;
  final bodyBottom = railY - r * 2 - u * 0.06;
  final bodyTop = bodyBottom - u;

  Color a(Color c) => c.withValues(alpha: c.a * opacity);

  void wheel(double cx) {
    final c = Offset(cx, railY - r);
    canvas.drawCircle(c, r, Paint()..color = a(const Color(0xFF111827)));
    canvas.drawCircle(
      c,
      r * 0.78,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.18
        ..color = a(const Color(0xFF94A3B8)),
    );
    final spoke = Paint()
      ..strokeWidth = math.max(0.8, r * 0.13)
      ..strokeCap = StrokeCap.round
      ..color = a(const Color(0xFFCBD5E1));
    for (var i = 0; i < 3; i++) {
      final ang = wheelTurn + i * math.pi / 3;
      final d = Offset(math.cos(ang), math.sin(ang)) * (r * 0.7);
      canvas.drawLine(c - d, c + d, spoke);
    }
    canvas.drawCircle(c, r * 0.2, Paint()..color = a(const Color(0xFFF1F5F9)));
  }

  void bogie(double cx) {
    final spread = u * 0.42;
    final frame = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, railY - r * 1.05),
        width: spread + r * 2.2,
        height: r * 0.9,
      ),
      Radius.circular(r * 0.4),
    );
    canvas.drawRRect(frame, Paint()..color = a(const Color(0xFF334155)));
    wheel(cx - spread / 2);
    wheel(cx + spread / 2);
    // Coupling rod connecting the wheel pins, moving with rotation.
    final pin = Offset(math.cos(wheelTurn), math.sin(wheelTurn)) * (r * 0.5);
    canvas.drawLine(
      Offset(cx - spread / 2, railY - r) + pin,
      Offset(cx + spread / 2, railY - r) + pin,
      Paint()
        ..strokeWidth = math.max(1, r * 0.22)
        ..strokeCap = StrokeCap.round
        ..color = a(const Color(0xFFE2E8F0)),
    );
  }

  void windowsRow(double left, double right, {int count = 5}) {
    final top = bodyTop + u * 0.2;
    final h = u * 0.3;
    final span = right - left;
    final w = span / (count * 1.45);
    final step = span / count;
    for (var i = 0; i < count; i++) {
      final x = left + step * i + (step - w) / 2;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, top, w, h),
        Radius.circular(u * 0.06),
      );
      if (lit) {
        canvas.drawRRect(
          rect.inflate(u * 0.08),
          Paint()
            ..color = a(livery.windowLit.withValues(alpha: 0.25))
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, u * 0.12),
        );
      }
      canvas.drawRRect(
        rect,
        Paint()..color = a(lit ? livery.windowLit : livery.window),
      );
      // Glass reflection.
      canvas.drawLine(
        Offset(x + w * 0.2, top + h * 0.75),
        Offset(x + w * 0.55, top + h * 0.2),
        Paint()
          ..strokeWidth = math.max(0.6, u * 0.04)
          ..color = a(Colors.white.withValues(alpha: lit ? 0.5 : 0.22)),
      );
    }
  }

  var x = rearX;

  // Coaches.
  for (var i = 0; i < geo.coaches; i++) {
    final left = x, right = x + geo.coachLength;
    final body = RRect.fromRectAndCorners(
      Rect.fromLTRB(left, bodyTop, right, bodyBottom),
      topLeft: Radius.circular(u * 0.22),
      topRight: Radius.circular(u * 0.22),
      bottomLeft: Radius.circular(u * 0.08),
      bottomRight: Radius.circular(u * 0.08),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [a(livery.body), a(livery.shade)],
        ).createShader(body.outerRect),
    );
    // Roof cap.
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTRB(
          left + u * 0.06,
          bodyTop - u * 0.08,
          right - u * 0.06,
          bodyTop + u * 0.06,
        ),
        topLeft: Radius.circular(u * 0.12),
        topRight: Radius.circular(u * 0.12),
      ),
      Paint()..color = a(livery.roof),
    );
    // Livery band.
    canvas.drawRect(
      Rect.fromLTRB(left, bodyTop + u * 0.62, right, bodyTop + u * 0.72),
      Paint()..color = a(livery.stripe),
    );
    // Doors at each end.
    final door = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, u * 0.03)
      ..color = a(Colors.black.withValues(alpha: 0.25));
    canvas.drawRect(
      Rect.fromLTRB(
        left + u * 0.12,
        bodyTop + u * 0.16,
        left + u * 0.38,
        bodyBottom - u * 0.06,
      ),
      door,
    );
    canvas.drawRect(
      Rect.fromLTRB(
        right - u * 0.38,
        bodyTop + u * 0.16,
        right - u * 0.12,
        bodyBottom - u * 0.06,
      ),
      door,
    );
    windowsRow(left + u * 0.45, right - u * 0.45);
    bogie(left + geo.coachLength * 0.2);
    bogie(left + geo.coachLength * 0.8);
    // Coupler to the next vehicle.
    canvas.drawRect(
      Rect.fromLTWH(
        right - u * 0.02,
        bodyBottom - u * 0.2,
        geo.gap + u * 0.04,
        u * 0.08,
      ),
      Paint()..color = a(const Color(0xFF475569)),
    );
    x = right + geo.gap;
  }

  // Locomotive with a sloped nose.
  final left = x, right = x + geo.locoLength;
  final nose = Path()
    ..moveTo(left, bodyBottom)
    ..lineTo(left, bodyTop + u * 0.18)
    ..quadraticBezierTo(left, bodyTop, left + u * 0.2, bodyTop)
    ..lineTo(right - u * 0.75, bodyTop)
    ..quadraticBezierTo(
      right - u * 0.2,
      bodyTop + u * 0.05,
      right,
      bodyTop + u * 0.62,
    )
    ..lineTo(right, bodyBottom - u * 0.06)
    ..quadraticBezierTo(right, bodyBottom, right - u * 0.06, bodyBottom)
    ..close();
  canvas.drawPath(
    nose,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [a(livery.body), a(livery.shade)],
      ).createShader(Rect.fromLTRB(left, bodyTop, right, bodyBottom)),
  );
  // Nose warning chevron.
  canvas.save();
  canvas.clipPath(nose);
  canvas.drawRect(
    Rect.fromLTRB(right - u * 0.5, bodyTop + u * 0.62, right, bodyBottom),
    Paint()..color = a(livery.nose),
  );
  canvas.drawRect(
    Rect.fromLTRB(
      left,
      bodyTop + u * 0.62,
      right - u * 0.5,
      bodyTop + u * 0.72,
    ),
    Paint()..color = a(livery.stripe),
  );
  canvas.restore();
  // Roof equipment + exhaust stack.
  final stackX = left + u * 0.55;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTRB(
        left + u * 0.3,
        bodyTop - u * 0.1,
        right - u * 1.0,
        bodyTop + u * 0.04,
      ),
      Radius.circular(u * 0.05),
    ),
    Paint()..color = a(livery.roof),
  );
  canvas.drawRect(
    Rect.fromLTRB(
      stackX - u * 0.08,
      bodyTop - u * 0.24,
      stackX + u * 0.08,
      bodyTop - u * 0.06,
    ),
    Paint()..color = a(const Color(0xFF0F172A)),
  );
  // Cab window (slanted).
  final cab = Path()
    ..moveTo(right - u * 0.78, bodyTop + u * 0.18)
    ..lineTo(right - u * 0.42, bodyTop + u * 0.18)
    ..lineTo(right - u * 0.18, bodyTop + u * 0.48)
    ..lineTo(right - u * 0.78, bodyTop + u * 0.48)
    ..close();
  canvas.drawPath(
    cab,
    Paint()..color = a(lit ? const Color(0xFFBAE6FD) : livery.window),
  );
  windowsRow(left + u * 0.3, right - u * 1.0, count: 3);
  // Headlight + beam.
  final lamp = Offset(right - u * 0.08, bodyBottom - u * 0.24);
  if (headlight) {
    if (lit) {
      final beam = Path()
        ..moveTo(lamp.dx, lamp.dy - u * 0.05)
        ..lineTo(lamp.dx + u * 3.2, lamp.dy - u * 0.55)
        ..lineTo(lamp.dx + u * 3.2, lamp.dy + u * 0.55)
        ..close();
      canvas.drawPath(
        beam,
        Paint()
          ..shader =
              LinearGradient(
                colors: [
                  a(const Color(0xFFFEF3C7).withValues(alpha: 0.55)),
                  a(const Color(0xFFFEF3C7).withValues(alpha: 0)),
                ],
              ).createShader(
                Rect.fromLTRB(
                  lamp.dx,
                  lamp.dy - u,
                  lamp.dx + u * 3.2,
                  lamp.dy + u,
                ),
              ),
      );
    }
    canvas.drawCircle(
      lamp,
      u * 0.07,
      Paint()..color = a(const Color(0xFFFFFBEB)),
    );
  }
  bogie(left + geo.locoLength * 0.24);
  bogie(left + geo.locoLength * 0.74);

  // Diesel exhaust puffs drifting backwards.
  if (smoke >= 0) {
    for (var i = 0; i < 6; i++) {
      final p = (smoke + i / 6) % 1.0;
      final c = Offset(
        stackX - p * u * 1.9,
        bodyTop -
            u * 0.3 -
            p * u * 1.0 -
            math.sin(p * math.pi * 2 + i) * u * 0.06,
      );
      canvas.drawCircle(
        c,
        u * (0.09 + p * 0.3),
        Paint()
          ..color = a(
            (lit ? const Color(0xFFCBD5E1) : Colors.white).withValues(
              alpha: (1 - p) * 0.38,
            ),
          ),
      );
    }
  }
}

/// Paints a straight track with rails and scrolling sleepers.
void paintTrack(
  Canvas canvas, {
  required double left,
  required double right,
  required double railY,
  required double unit,
  double scroll = 0,
  Color rail = const Color(0xFF94A3B8),
  Color sleeper = const Color(0xFF7C5A3A),
  double opacity = 1,
}) {
  final step = unit * 0.55;
  final sp = Paint()..color = sleeper.withValues(alpha: sleeper.a * opacity);
  var x = left - (scroll % step);
  while (x < right) {
    canvas.drawRect(
      Rect.fromLTWH(x, railY - unit * 0.02, unit * 0.18, unit * 0.12),
      sp,
    );
    x += step;
  }
  final rp = Paint()
    ..strokeWidth = math.max(1, unit * 0.06)
    ..color = rail.withValues(alpha: rail.a * opacity);
  canvas.drawLine(Offset(left, railY), Offset(right, railY), rp);
}

// ─────────────────────────────────────────────────────────────────────────────
// Railway scene (hero)
// ─────────────────────────────────────────────────────────────────────────────

/// A cinematic, endlessly running railway panorama: sky, sun or moon and
/// stars, drifting clouds, parallax hills, trees and telegraph poles, and a
/// train with turning wheels and smoke rolling across the landscape.
class RailwayScene extends StatefulWidget {
  final double height;
  final Widget? child;
  final int coaches;
  final double radius;

  /// Whether the train cruises across (true) or holds in frame (false).
  final bool travel;

  /// Brightness override; follows the theme when null.
  final bool? night;

  /// Train scale as a fraction of [height]; smaller keeps the train under
  /// header text.
  final double trainScale;

  const RailwayScene({
    super.key,
    required this.height,
    this.child,
    this.coaches = 3,
    this.radius = 0,
    this.travel = true,
    this.night,
    this.trainScale = 0.16,
  });

  @override
  State<RailwayScene> createState() => _RailwaySceneState();
}

class _RailwaySceneState extends State<RailwayScene>
    with SingleTickerProviderStateMixin, _SceneClock {
  @override
  Widget build(BuildContext context) {
    final night =
        widget.night ?? Theme.of(context).brightness == Brightness.dark;
    final r = BorderRadius.vertical(bottom: Radius.circular(widget.radius));
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: r,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: _ScenePainter(
                  seconds: seconds,
                  night: night,
                  coaches: widget.coaches,
                  travel: widget.travel,
                  trainScale: widget.trainScale,
                ),
              ),
            ),
            ?widget.child,
          ],
        ),
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  final ValueNotifier<double> seconds;
  final bool night;
  final int coaches;
  final bool travel;
  final double trainScale;

  _ScenePainter({
    required this.seconds,
    required this.night,
    required this.coaches,
    required this.travel,
    required this.trainScale,
  }) : super(repaint: seconds);

  static double _hash(int n) {
    final x = math.sin(n * 127.1 + 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    final t = seconds.value;
    final ground = h * 0.82;

    // Sky.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: night
              ? const [Color(0xFF050814), Color(0xFF101C3A), Color(0xFF2C2560)]
              : const [Color(0xFF0B4F6C), Color(0xFF1B8C93), Color(0xFFF2B872)],
          stops: const [0, 0.6, 1],
        ).createShader(Offset.zero & size),
    );

    // Stars / sun.
    if (night) {
      final star = Paint();
      for (var i = 0; i < 40; i++) {
        final sx = _hash(i) * w, sy = _hash(i + 99) * ground * 0.7;
        final tw = 0.4 + 0.6 * (0.5 + 0.5 * math.sin(t * 2 + i));
        star.color = Colors.white.withValues(alpha: 0.6 * tw);
        canvas.drawCircle(Offset(sx, sy), i % 6 == 0 ? 1.3 : 0.8, star);
      }
      final moon = Offset(w * 0.82, h * 0.2);
      canvas.drawCircle(
        moon,
        h * 0.2,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFDE68A).withValues(alpha: 0.25),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: moon, radius: h * 0.2)),
      );
      canvas.drawCircle(
        moon,
        h * 0.06,
        Paint()..color = const Color(0xFFFEF9C3),
      );
      canvas.drawCircle(
        moon + Offset(h * 0.025, -h * 0.015),
        h * 0.055,
        Paint()..color = const Color(0xFF101C3A),
      );
    } else {
      final sun = Offset(w * 0.8, ground * 0.55);
      canvas.drawCircle(
        sun,
        h * 0.34,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFE7A3).withValues(alpha: 0.7),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: sun, radius: h * 0.34)),
      );
      canvas.drawCircle(
        sun,
        h * 0.08,
        Paint()..color = const Color(0xFFFFF3C4),
      );
    }

    // Clouds.
    final cloud = Paint()
      ..color = Colors.white.withValues(alpha: night ? 0.06 : 0.28);
    for (var i = 0; i < 4; i++) {
      final span = w + 160;
      final cx = (w + 80) - ((t * (6 + i * 3) + _hash(i + 7) * span) % span);
      final cy = h * (0.12 + _hash(i + 3) * 0.3);
      final s = 0.7 + _hash(i + 11) * 0.6;
      for (final o in const [
        Offset(0, 0),
        Offset(18, -8),
        Offset(36, 0),
        Offset(18, 4),
      ]) {
        canvas.drawCircle(Offset(cx + o.dx * s, cy + o.dy * s), 14 * s, cloud);
      }
    }

    // Far hills.
    void hills(
      double speed,
      double amp,
      double base,
      Color color,
      double freq,
    ) {
      final off = t * speed;
      final path = Path()..moveTo(0, h);
      for (double x = 0; x <= w + 8; x += 8) {
        final y =
            base -
            amp *
                (0.6 * math.sin((x + off) * freq) +
                    0.4 * math.sin((x + off) * freq * 2.3 + 1));
        path.lineTo(x, y);
      }
      path
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    hills(
      6,
      h * 0.09,
      ground - h * 0.16,
      night
          ? const Color(0xFF1B2450)
          : const Color(0xFF2F7F7A).withValues(alpha: 0.8),
      0.012,
    );
    hills(
      16,
      h * 0.06,
      ground - h * 0.06,
      night ? const Color(0xFF13234A) : const Color(0xFF1F6B5A),
      0.02,
    );

    // Trees on the near bank.
    final treeSpan = 46.0;
    final tOff = t * 34;
    final baseIdx = (tOff / treeSpan).floor();
    for (var k = -1; k < w / treeSpan + 2; k++) {
      final idx = baseIdx + k;
      final x = k * treeSpan - (tOff % treeSpan) + _hash(idx) * 20;
      final th = h * (0.06 + _hash(idx + 5) * 0.06);
      final y = ground - h * 0.03;
      final trunk = Paint()
        ..color = night ? const Color(0xFF0B1328) : const Color(0xFF3B2F25);
      canvas.drawRect(
        Rect.fromLTWH(x - 1.2, y - th * 0.4, 2.4, th * 0.4),
        trunk,
      );
      final leaf = Paint()
        ..color = night
            ? const Color(0xFF0E1E3A)
            : Color.lerp(
                const Color(0xFF166534),
                const Color(0xFF15803D),
                _hash(idx + 9),
              )!;
      if (_hash(idx + 2) > 0.5) {
        // Palm-ish round tree.
        canvas.drawCircle(Offset(x, y - th * 0.6), th * 0.38, leaf);
      } else {
        final p = Path()
          ..moveTo(x - th * 0.32, y - th * 0.3)
          ..lineTo(x, y - th * 1.1)
          ..lineTo(x + th * 0.32, y - th * 0.3)
          ..close();
        canvas.drawPath(p, leaf);
      }
    }

    // Ground + ballast.
    canvas.drawRect(
      Rect.fromLTRB(0, ground - h * 0.03, w, h),
      Paint()
        ..color = night ? const Color(0xFF0A1226) : const Color(0xFF2A5B3F),
    );
    canvas.drawRect(
      Rect.fromLTRB(0, ground, w, ground + h * 0.05),
      Paint()
        ..color = night ? const Color(0xFF1E2537) : const Color(0xFF6B6B6B),
    );

    final unit = h * trainScale;
    final trackScroll = t * 120;

    // Telegraph poles and wires (fast parallax, in front of hills).
    final poleSpan = w * 0.55;
    final pOff = trackScroll * 0.9;
    final poleTop = ground - h * 0.42;
    final wire = Paint()
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke
      ..color = (night ? Colors.white : Colors.black).withValues(alpha: 0.18);
    final pole = Paint()
      ..color = night ? const Color(0xFF1F2A44) : const Color(0xFF4B3A2A);
    double? prevX;
    for (var k = -1; k < w / poleSpan + 2; k++) {
      final x = k * poleSpan - (pOff % poleSpan);
      canvas.drawRect(
        Rect.fromLTWH(x - 1.5, poleTop, 3, ground - poleTop),
        pole,
      );
      canvas.drawRect(Rect.fromLTWH(x - 9, poleTop + 4, 18, 2.4), pole);
      if (prevX != null) {
        final sag = Path()
          ..moveTo(prevX, poleTop + 5)
          ..quadraticBezierTo((prevX + x) / 2, poleTop + 18, x, poleTop + 5);
        canvas.drawPath(sag, wire);
      }
      prevX = x;
    }

    paintTrack(
      canvas,
      left: 0,
      right: w,
      railY: ground,
      unit: unit,
      scroll: trackScroll,
      rail: night ? const Color(0xFF64748B) : const Color(0xFFCBD5E1),
      sleeper: night ? const Color(0xFF3B2F2A) : const Color(0xFF5B4030),
    );

    // The train.
    final geo = TrainGeometry(unit, coaches);
    double rearX;
    double alpha = 1;
    if (travel) {
      final cycle = geo.length + w + 40;
      final pos = (t * 55) % cycle;
      rearX = -geo.length - 20 + pos;
    } else {
      rearX = w * 0.52 - geo.length / 2 + math.sin(t * 0.5) * 10;
    }
    final bob = math.sin(t * 9) * 0.5;
    paintTrain(
      canvas,
      rearX: rearX,
      railY: ground + bob,
      geo: geo,
      wheelTurn: trackScroll / geo.wheelRadius,
      smoke: (t * 0.9) % 1,
      lit: night,
      opacity: alpha,
    );
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.night != night ||
      old.coaches != coaches ||
      old.travel != travel ||
      old.trainScale != trainScale;
}

// ─────────────────────────────────────────────────────────────────────────────
// Route track
// ─────────────────────────────────────────────────────────────────────────────

/// A station-to-station track with a small train.
///
/// With [progress] null the train shuttles continuously ("searching");
/// otherwise it glides to that fraction of the route.
class RouteTrack extends StatefulWidget {
  final double? progress;
  final double height;
  final bool onDark;
  final Color accent;

  const RouteTrack({
    super.key,
    this.progress,
    this.height = 46,
    this.onDark = true,
    this.accent = RailPalette.emerald,
  });

  @override
  State<RouteTrack> createState() => _RouteTrackState();
}

class _RouteTrackState extends State<RouteTrack>
    with SingleTickerProviderStateMixin, _SceneClock {
  double _shown = 0;

  @override
  Widget build(BuildContext context) {
    final target = widget.progress;
    if (target == null) {
      return SizedBox(
        height: widget.height,
        child: CustomPaint(
          size: Size.infinite,
          painter: _TrackPainter(
            seconds: seconds,
            fixed: null,
            onDark: widget.onDark,
            accent: widget.accent,
          ),
        ),
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: _shown, end: target.clamp(0, 1).toDouble()),
      duration: _motionFrozen(context)
          ? Duration.zero
          : const Duration(milliseconds: 900),
      curve: Curves.easeInOutCubic,
      onEnd: () => _shown = target,
      builder: (context, p, _) => SizedBox(
        height: widget.height,
        child: CustomPaint(
          size: Size.infinite,
          painter: _TrackPainter(
            seconds: seconds,
            fixed: p,
            onDark: widget.onDark,
            accent: widget.accent,
          ),
        ),
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  final ValueNotifier<double> seconds;
  final double? fixed;
  final bool onDark;
  final Color accent;

  _TrackPainter({
    required this.seconds,
    required this.fixed,
    required this.onDark,
    required this.accent,
  }) : super(repaint: seconds);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0) return;
    final railY = h * 0.78;
    final unit = h * 0.42;
    const pad = 10.0;
    paintTrack(
      canvas,
      left: pad,
      right: w - pad,
      railY: railY,
      unit: unit,
      rail: onDark
          ? Colors.white.withValues(alpha: 0.55)
          : const Color(0xFF94A3B8),
      sleeper: onDark
          ? Colors.white.withValues(alpha: 0.18)
          : const Color(0xFFCBD5E1),
    );
    for (final x in [pad, w - pad]) {
      canvas.drawCircle(
        Offset(x, railY),
        6,
        Paint()..color = accent.withValues(alpha: 0.25),
      );
      canvas.drawCircle(Offset(x, railY), 3.5, Paint()..color = accent);
    }
    final geo = TrainGeometry(unit, 1);
    final travel = w - pad * 2 - geo.length - 8;
    double p;
    double alpha = 1;
    if (fixed != null) {
      p = fixed!;
    } else {
      final cyc = (seconds.value / 6) % 1.0;
      p = Curves.easeInOutSine.transform(cyc);
      alpha = cyc < 0.08 ? cyc / 0.08 : (cyc > 0.92 ? (1 - cyc) / 0.08 : 1);
    }
    final rear = pad + 4 + travel * p;
    paintTrain(
      canvas,
      rearX: rear,
      railY: railY,
      geo: geo,
      livery: onDark ? TrainLivery.ghost : TrainLivery.national,
      wheelTurn: (rear) / geo.wheelRadius,
      smoke: fixed != null ? -1 : (seconds.value * 0.9) % 1,
      opacity: alpha,
    );
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.fixed != fixed || old.onDark != onDark || old.accent != accent;
}

// ─────────────────────────────────────────────────────────────────────────────
// Split-flap departure board
// ─────────────────────────────────────────────────────────────────────────────

/// Railway departure-board text: each character flips through letters
/// before landing on the target, staggered left to right.
class SplitFlapText extends StatefulWidget {
  final String text;
  final double size;
  final Color color;
  final Color tile;
  final int? minLength;

  const SplitFlapText(
    this.text, {
    super.key,
    this.size = 18,
    this.color = const Color(0xFFFDE68A),
    this.tile = const Color(0xFF111827),
    this.minLength,
  });

  @override
  State<SplitFlapText> createState() => _SplitFlapTextState();
}

class _SplitFlapTextState extends State<SplitFlapText>
    with SingleTickerProviderStateMixin {
  static const _glyphs = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void didUpdateWidget(SplitFlapText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var target = widget.text.toUpperCase();
    final min = widget.minLength;
    if (min != null && target.length < min) target = target.padRight(min);
    final s = widget.size;
    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = MediaQuery.maybeDisableAnimationsOf(context) == true
              ? 1.0
              : _c.value;
          return Wrap(
            spacing: s * 0.12,
            runSpacing: s * 0.2,
            children: [
              for (var i = 0; i < target.length; i++) _flap(target, i, v, s),
            ],
          );
        },
      ),
    );
  }

  Widget _flap(String target, int i, double v, double s) {
    final ch = target[i];
    final settleAt = 0.35 + 0.6 * (i / math.max(1, target.length));
    final settled = v >= settleAt || ch == ' ';
    final shown = settled
        ? ch
        : _glyphs[((v * 37).floor() * 7 + i * 13) % _glyphs.length];
    return Container(
      width: s * 0.82,
      height: s * 1.3,
      decoration: BoxDecoration(
        color: ch == ' ' ? widget.tile.withValues(alpha: 0.5) : widget.tile,
        borderRadius: BorderRadius.circular(s * 0.14),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            shown,
            style: TextStyle(
              color: widget.color,
              fontSize: s,
              height: 1,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            child: Container(
              height: 1,
              color: Colors.black.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

/// Short station code for boards, e.g. "Chattogram" → "CTG".
String stationCode(String station) {
  const known = {
    'dhaka': 'DHK',
    'chattogram': 'CTG',
    'sylhet': 'SYL',
    "cox's bazar": 'CXB',
    'rajshahi': 'RJH',
    'khulna': 'KHL',
    'rangpur': 'RGP',
    'dinajpur': 'DNJ',
    'mymensingh': 'MYM',
    'dhaka_cantonment': 'DKC',
    'biman_bandar': 'APT',
  };
  final s = station.trim();
  if (s.isEmpty) return '---';
  final k = known[s.toLowerCase()];
  if (k != null) return k;
  final letters = s.replaceAll(RegExp('[^A-Za-z]'), '').toUpperCase();
  if (letters.length <= 3) return letters.padRight(3, '-');
  return letters.substring(0, 3);
}
