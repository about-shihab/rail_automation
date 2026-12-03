import 'package:flutter/material.dart';

/// Rail Pro design tokens — "Night Express".
///
/// A deep-ink night palette lit by an emerald → aqua signal gradient (a nod to
/// Bangladesh's green), warm amber for credits and a signal-rose for alerts.
/// Every screen derives its colours, radii, spacing, motion and elevation
/// from this file so the app reads as one system on iOS and Android.
abstract final class RailPalette {
  // Brand
  static const emerald = Color(0xFF10B981);
  static const emeraldDeep = Color(0xFF047857);
  static const aqua = Color(0xFF22D3EE);
  static const indigo = Color(0xFF6366F1);
  static const violet = Color(0xFF8B5CF6);
  static const amber = Color(0xFFF5B83D);
  static const rose = Color(0xFFF43F5E);
  static const sky = Color(0xFF38BDF8);

  // Night (dark) surfaces
  static const ink = Color(0xFF060913);
  static const night = Color(0xFF0B1120);
  static const nightCard = Color(0xFF111A2E);
  static const nightRaised = Color(0xFF16223A);
  static const nightLine = Color(0xFF223050);
  static const nightInput = Color(0xFF0E1628);

  // Day (light) surfaces
  static const mist = Color(0xFFF3F6FB);
  static const paper = Color(0xFFFFFFFF);
  static const cloud = Color(0xFFF7F9FC);
  static const line = Color(0xFFE3E8F1);
  static const lineStrong = Color(0xFFD0D8E6);

  // Text
  static const textOnNight = Color(0xFFF1F5FF);
  static const textOnNightSoft = Color(0xFFA6B4CF);
  static const textOnNightMuted = Color(0xFF8394B3);
  static const textOnDay = Color(0xFF0B1324);
  static const textOnDaySoft = Color(0xFF3B4A66);
  static const textOnDayMuted = Color(0xFF5E6C86);
}

/// Spacing scale (4-pt grid).
abstract final class Space {
  static const double xxs = 2,
      xs = 4,
      sm = 8,
      md = 12,
      lg = 16,
      xl = 20,
      xxl = 24,
      xxxl = 32,
      huge = 48;

  /// Horizontal page gutter.
  static const double gutter = 20;
}

/// Corner radii.
abstract final class Radii {
  static const double xs = 8, sm = 12, md = 16, lg = 20, xl = 26, xxl = 32;
  static const pill = 999.0;

  static BorderRadius all(double r) => BorderRadius.circular(r);
}

/// Motion durations & curves. Callers should honour reduced-motion via
/// [Motion.of].
abstract final class Motion {
  static const fast = Duration(milliseconds: 160);
  static const base = Duration(milliseconds: 260);
  static const slow = Duration(milliseconds: 420);
  static const curve = Curves.easeOutCubic;
  static const spring = Curves.easeOutBack;

  /// [d] or zero when the platform asks for reduced motion.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.maybeDisableAnimationsOf(context) == true ? Duration.zero : d;
}

/// Signature gradients.
abstract final class RailGradients {
  /// The brand signal: emerald → aqua.
  static const brand = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0EA372), Color(0xFF0C9FB5)],
  );

  /// Brighter variant for glows and indicators.
  static const signal = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [RailPalette.emerald, RailPalette.aqua],
  );

  /// Header sky: deep night with an indigo horizon.
  static const nightSky = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF071A1F), Color(0xFF0A1F33), Color(0xFF1A1748)],
    stops: [0, 0.55, 1],
  );

  /// Daylight header: still rich so white text stays legible.
  static const daySky = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF065F46), Color(0xFF0E7490), Color(0xFF3730A3)],
    stops: [0, 0.6, 1],
  );

  static const gold = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFCD34D), Color(0xFFF59E0B)],
  );

  static const danger = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF43F5E), Color(0xFFE11D48)],
  );

  static LinearGradient header(bool isDark) => isDark ? nightSky : daySky;
}

/// Elevation recipes.
abstract final class Shadows {
  static List<BoxShadow> card(bool isDark) => isDark
      ? [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ]
      : [
          BoxShadow(
            color: const Color(0xFF1E2A4A).withValues(alpha: 0.07),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: const Color(0xFF1E2A4A).withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ];

  static List<BoxShadow> glow(Color c, {double strength = 0.35}) => [
    BoxShadow(
      color: c.withValues(alpha: strength),
      blurRadius: 22,
      offset: const Offset(0, 8),
    ),
  ];
}
