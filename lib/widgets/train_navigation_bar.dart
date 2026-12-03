import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/app_theme.dart';

/// Destination item for [TrainNavigationBar].
class TrainDestination {
  final Widget? icon;
  final Widget? selectedIcon;
  final String label;
  final bool showBadge;
  final Color badgeColor;
  final String? badgeText;

  const TrainDestination({
    this.icon,
    this.selectedIcon,
    required this.label,
    this.showBadge = false,
    this.badgeColor = AppColors.primary,
    this.badgeText,
  });
}

/// The app's navigation as a train standing at a platform.
///
/// The first destination is the locomotive, the rest are bogie coaches
/// coupled behind it on a track. The active coach lights up with glowing
/// windows; choosing another one jolts the whole train towards it, spins
/// every wheel and puffs smoke from the locomotive. A yellow tactile strip
/// marks the platform edge.
class TrainNavigationBar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<TrainDestination> destinations;

  const TrainNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  @override
  State<TrainNavigationBar> createState() => _TrainNavigationBarState();
}

class _TrainNavigationBarState extends State<TrainNavigationBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shunt = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 820),
  );
  double _dir = 1;
  double _wheelBase = 0;

  @override
  void didUpdateWidget(TrainNavigationBar old) {
    super.didUpdateWidget(old);
    if (old.selectedIndex != widget.selectedIndex) {
      _wheelBase += _dir * math.pi * 4 * _shunt.value;
      _dir = widget.selectedIndex > old.selectedIndex ? 1 : -1;
      if (MediaQuery.maybeDisableAnimationsOf(context) != true) {
        _shunt.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _shunt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final n = widget.destinations.length;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? RailPalette.night : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.1),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Platform edge tactile strip.
          const SizedBox(height: 8),
          SizedBox(
            height: 4,
            child: CustomPaint(
              size: Size.infinite,
              painter: _PlatformEdgePainter(isDark: isDark),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(10, 8, 10, bottom > 0 ? bottom : 10),
            child: AnimatedBuilder(
              animation: _shunt,
              builder: (context, _) {
                final v = Curves.easeOut.transform(_shunt.value);
                final jolt = math.sin(_shunt.value * math.pi) * 7 * _dir;
                final wheel = _wheelBase + _dir * math.pi * 4 * v;
                final puffing = _shunt.isAnimating;
                return SizedBox(
                  height: 78,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _RailPainter(isDark: isDark, offset: jolt),
                        ),
                      ),
                      Transform.translate(
                        offset: Offset(jolt, 0),
                        child: Row(
                          children: [
                            for (var i = 0; i < n; i++)
                              Expanded(
                                child: _Vehicle(
                                  destination: widget.destinations[i],
                                  index: i,
                                  isLoco: i == 0,
                                  isLast: i == n - 1,
                                  selected: i == widget.selectedIndex,
                                  isDark: isDark,
                                  wheelTurn: wheel,
                                  smoke: puffing && i == 0
                                      ? _shunt.value
                                      : null,
                                  onTap: () {
                                    if (i != widget.selectedIndex) {
                                      HapticFeedback.selectionClick();
                                    }
                                    widget.onDestinationSelected(i);
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Vehicle extends StatelessWidget {
  final TrainDestination destination;
  final int index;
  final bool isLoco, isLast, selected, isDark;
  final double wheelTurn;
  final double? smoke;
  final VoidCallback onTap;

  const _Vehicle({
    required this.destination,
    required this.index,
    required this.isLoco,
    required this.isLast,
    required this.selected,
    required this.isDark,
    required this.wheelTurn,
    required this.smoke,
    required this.onTap,
  });

  static const _fallbackIcons = [
    Icons.home_rounded,
    Icons.explore_rounded,
    Icons.radar_rounded,
    Icons.confirmation_number_rounded,
    Icons.person_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? Colors.white
        : (isDark ? RailPalette.textOnNightSoft : RailPalette.textOnDaySoft);
    final icon =
        (selected ? destination.selectedIcon : null) ??
        destination.icon ??
        Icon(_fallbackIcons[index % _fallbackIcons.length]);

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedSlide(
          offset: Offset(0, selected ? -0.04 : 0),
          duration: Motion.of(context, Motion.base),
          curve: Curves.easeOutBack,
          child: CustomPaint(
            painter: _VehiclePainter(
              isLoco: isLoco,
              selected: selected,
              isDark: isDark,
              wheelTurn: wheelTurn,
              smoke: smoke,
              badge: destination.showBadge ? destination.badgeColor : null,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconTheme(
                    data: IconThemeData(color: fg, size: 20),
                    child: icon,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DefaultTextStyle.of(context).style.copyWith(
                      color: fg,
                      fontSize: 10.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VehiclePainter extends CustomPainter {
  final bool isLoco, selected, isDark;
  final double wheelTurn;
  final double? smoke;
  final Color? badge;

  _VehiclePainter({
    required this.isLoco,
    required this.selected,
    required this.isDark,
    required this.wheelTurn,
    required this.smoke,
    required this.badge,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    const gap = 3.0;
    const wheelR = 4.2;
    final bodyRect = Rect.fromLTRB(gap, 4, w - gap, h - wheelR * 2 - 3);

    // Body shape: locomotive has a sloped nose facing left.
    final Path body;
    if (isLoco) {
      final b = bodyRect;
      body = Path()
        ..moveTo(b.right, b.bottom)
        ..lineTo(b.right, b.top + 6)
        ..quadraticBezierTo(b.right, b.top, b.right - 6, b.top)
        ..lineTo(b.left + 18, b.top)
        ..quadraticBezierTo(
          b.left + 4,
          b.top + 2,
          b.left,
          b.top + b.height * 0.55,
        )
        ..lineTo(b.left, b.bottom - 3)
        ..quadraticBezierTo(b.left, b.bottom, b.left + 3, b.bottom)
        ..close();
    } else {
      body = Path()
        ..addRRect(
          RRect.fromRectAndCorners(
            bodyRect,
            topLeft: const Radius.circular(9),
            topRight: const Radius.circular(9),
            bottomLeft: const Radius.circular(4),
            bottomRight: const Radius.circular(4),
          ),
        );
    }

    if (selected) {
      canvas.drawShadow(body, RailPalette.emerald, 6, false);
    }
    final fill = Paint();
    if (selected) {
      fill.shader = RailGradients.brand.createShader(bodyRect);
    } else {
      fill.color = isDark ? RailPalette.nightRaised : const Color(0xFFF1F5F9);
    }
    canvas.drawPath(body, fill);
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = selected
            ? Colors.white.withValues(alpha: 0.25)
            : (isDark ? RailPalette.nightLine : RailPalette.lineStrong),
    );

    // Window strip.
    final wins = isLoco ? 2 : 4;
    final stripLeft = bodyRect.left + (isLoco ? 18 : 8);
    final stripRight = bodyRect.right - 8;
    final ww = (stripRight - stripLeft) / (wins * 1.6);
    final step = (stripRight - stripLeft) / wins;
    for (var i = 0; i < wins; i++) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          stripLeft + step * i + (step - ww) / 2,
          bodyRect.top + 4,
          ww,
          5,
        ),
        const Radius.circular(1.5),
      );
      if (selected) {
        canvas.drawRRect(
          r.inflate(2),
          Paint()
            ..color = const Color(0xFFFDE68A).withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
        );
      }
      canvas.drawRRect(
        r,
        Paint()
          ..color = selected
              ? const Color(0xFFFDE68A)
              : (isDark ? const Color(0xFF2A3A5C) : const Color(0xFFCBD5E1)),
      );
    }
    if (isLoco) {
      // Headlight on the nose.
      canvas.drawCircle(
        Offset(bodyRect.left + 3, bodyRect.bottom - 7),
        2.2,
        Paint()..color = selected ? const Color(0xFFFFFBEB) : RailPalette.amber,
      );
    }

    // Couplers to the neighbour.
    canvas.drawRect(
      Rect.fromLTWH(w - gap - 0.5, bodyRect.bottom - 6, gap * 2 + 1, 2.4),
      Paint()
        ..color = isDark ? const Color(0xFF475569) : const Color(0xFF94A3B8),
    );

    // Bogies with spoked wheels.
    final wheelY = h - wheelR - 1;
    final wheelPaint = Paint()
      ..color = isDark ? const Color(0xFF0F172A) : const Color(0xFF334155);
    final spoke = Paint()
      ..color = isDark ? const Color(0xFF94A3B8) : const Color(0xFFE2E8F0)
      ..strokeWidth = 1;
    for (final fx in const [0.22, 0.78]) {
      final cx = bodyRect.left + bodyRect.width * fx;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, wheelY - 2), width: 20, height: 4),
          const Radius.circular(2),
        ),
        Paint()
          ..color = isDark ? const Color(0xFF334155) : const Color(0xFF64748B),
      );
      for (final dx in const [-5.5, 5.5]) {
        final c = Offset(cx + dx, wheelY);
        canvas.drawCircle(c, wheelR, wheelPaint);
        final d =
            Offset(math.cos(wheelTurn), math.sin(wheelTurn)) * (wheelR - 1);
        canvas.drawLine(c - d, c + d, spoke);
        final d2 = Offset(-d.dy, d.dx);
        canvas.drawLine(c - d2, c + d2, spoke);
      }
    }

    // Smoke puffs from the locomotive while the train shunts.
    final s = smoke;
    if (isLoco && s != null) {
      for (var i = 0; i < 4; i++) {
        final p = (s * 1.2 - i * 0.18).clamp(0.0, 1.0);
        if (p <= 0 || p >= 1) continue;
        canvas.drawCircle(
          Offset(bodyRect.right - 14 + p * 16, bodyRect.top - 2 - p * 16),
          3 + p * 6,
          Paint()
            ..color = (isDark ? Colors.white : const Color(0xFF94A3B8))
                .withValues(alpha: (1 - p) * 0.45),
        );
      }
    }

    // Attention lamp.
    final bc = badge;
    if (bc != null) {
      final c = Offset(bodyRect.right - 7, bodyRect.top + 2);
      canvas.drawCircle(
        c,
        6,
        Paint()
          ..color = bc.withValues(alpha: 0.4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(c, 4, Paint()..color = selected ? Colors.white : bc);
      canvas.drawCircle(
        c,
        4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = isDark ? RailPalette.night : Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(_VehiclePainter old) =>
      old.selected != selected ||
      old.isDark != isDark ||
      old.wheelTurn != wheelTurn ||
      old.smoke != smoke ||
      old.badge != badge;
}

class _RailPainter extends CustomPainter {
  final bool isDark;
  final double offset;
  _RailPainter({required this.isDark, required this.offset});

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height - 0.5;
    final sleeper = Paint()
      ..color = isDark ? const Color(0xFF2B2420) : const Color(0xFFD6C7B5);
    for (double x = -(offset % 12); x < size.width; x += 12) {
      canvas.drawRect(Rect.fromLTWH(x, y - 2, 6, 3), sleeper);
    }
    canvas.drawLine(
      Offset(0, y - 1),
      Offset(size.width, y - 1),
      Paint()
        ..strokeWidth = 1.6
        ..color = isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
    );
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.isDark != isDark || old.offset != offset;
}

class _PlatformEdgePainter extends CustomPainter {
  final bool isDark;
  _PlatformEdgePainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = RailPalette.amber.withValues(alpha: isDark ? 0.75 : 0.9);
    final dot = Paint()
      ..color = (isDark ? RailPalette.night : Colors.white).withValues(
        alpha: 0.6,
      );
    const inset = 22.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(inset, 0, size.width - inset, size.height),
        const Radius.circular(2),
      ),
      p,
    );
    for (double x = inset + 4; x < size.width - inset - 2; x += 7) {
      canvas.drawCircle(Offset(x, size.height / 2), 0.9, dot);
    }
  }

  @override
  bool shouldRepaint(_PlatformEdgePainter old) => old.isDark != isDark;
}
