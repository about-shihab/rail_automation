import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/tokens.dart';
import '../design/aurora_header.dart';

export '../design/tokens.dart';

// ─── Colour roles ───────────────────────────────────────────────────────────
//
// Semantic colour roles used by every screen. Values come from the
// "Night Express" palette in `design/tokens.dart`.

class AppColors {
  // Brand
  static const primary = RailPalette.emerald;
  static const primaryDark = RailPalette.emeraldDeep;
  static const primaryGlow = Color(0x3310B981);
  static const accent = RailPalette.aqua;
  static const gold = RailPalette.amber;
  static const indigo = RailPalette.indigo;

  // Dark surfaces
  static const darkBg = RailPalette.ink;
  static const darkSurface = RailPalette.night;
  static const darkCard = RailPalette.nightCard;
  static const darkCardBorder = RailPalette.nightLine;
  static const darkInput = RailPalette.nightInput;
  static const darkInputBorder = RailPalette.nightLine;

  // Light surfaces
  static const lightBg = RailPalette.mist;
  static const lightSurface = RailPalette.paper;
  static const lightCard = RailPalette.paper;
  static const lightCardBorder = RailPalette.line;
  static const lightInput = RailPalette.cloud;
  static const lightInputBorder = RailPalette.lineStrong;

  // Text
  static const darkTextPrimary = RailPalette.textOnNight;
  static const darkTextSecondary = RailPalette.textOnNightSoft;
  static const darkTextMuted = RailPalette.textOnNightMuted;
  static const lightTextPrimary = RailPalette.textOnDay;
  static const lightTextSecondary = RailPalette.textOnDaySoft;
  static const lightTextMuted = RailPalette.textOnDayMuted;

  // Status
  static const success = RailPalette.emerald;
  static const warning = RailPalette.amber;
  static const error = RailPalette.rose;
  static const info = RailPalette.sky;

  // Header gradient anchors (kept for screens that paint their own bars).
  static const appBarGradientStart = Color(0xFF071A1F);
  static const appBarGradientEnd = Color(0xFF0A1F33);

  // Helpers
  static Color scaffoldBg(bool isDark) => isDark ? darkBg : lightBg;
  static Color surface(bool isDark) => isDark ? darkSurface : lightSurface;
  static Color cardBg(bool isDark) => isDark ? darkCard : lightCard;
  static Color cardBorder(bool isDark) =>
      isDark ? darkCardBorder : lightCardBorder;
  static Color textPrimary(bool isDark) =>
      isDark ? darkTextPrimary : lightTextPrimary;
  static Color textSecondary(bool isDark) =>
      isDark ? darkTextSecondary : lightTextSecondary;
  static Color textMuted(bool isDark) =>
      isDark ? darkTextMuted : lightTextMuted;
  static Color inputFill(bool isDark) => isDark ? darkInput : lightInput;
  static Color inputBorder(bool isDark) =>
      isDark ? darkInputBorder : lightInputBorder;

  /// Brand colour tuned for text/icons on the current surface.
  static Color brandOn(bool isDark) => isDark ? primary : primaryDark;

  // Legacy alias
  static const appBarGreen = appBarGradientEnd;
}

// ─── Theme data ─────────────────────────────────────────────────────────────

class AppThemes {
  static ThemeData get darkTheme => _build(Brightness.dark);
  static ThemeData get lightTheme => _build(Brightness.light);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final brand = AppColors.brandOn(isDark);
    final scheme = ColorScheme(
      brightness: brightness,
      primary: brand,
      onPrimary: Colors.white,
      primaryContainer: brand.withValues(alpha: isDark ? 0.22 : 0.12),
      onPrimaryContainer: isDark ? AppColors.primary : AppColors.primaryDark,
      secondary: isDark ? AppColors.accent : const Color(0xFF0E7490),
      onSecondary: isDark ? Colors.black : Colors.white,
      tertiary: AppColors.indigo,
      onTertiary: Colors.white,
      error: AppColors.error,
      onError: Colors.white,
      surface: AppColors.surface(isDark),
      onSurface: AppColors.textPrimary(isDark),
      onSurfaceVariant: AppColors.textSecondary(isDark),
      surfaceContainerLowest: AppColors.scaffoldBg(isDark),
      surfaceContainerLow: isDark ? RailPalette.night : RailPalette.cloud,
      surfaceContainer: AppColors.cardBg(isDark),
      surfaceContainerHigh: isDark ? RailPalette.nightRaised : RailPalette.mist,
      surfaceContainerHighest: isDark
          ? const Color(0xFF1C2A46)
          : const Color(0xFFE9EEF6),
      outline: AppColors.cardBorder(isDark),
      outlineVariant: AppColors.cardBorder(isDark).withValues(alpha: 0.6),
      shadow: Colors.black,
      inverseSurface: isDark ? RailPalette.paper : RailPalette.night,
      onInverseSurface: isDark
          ? RailPalette.textOnDay
          : RailPalette.textOnNight,
      surfaceTint: Colors.transparent,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );
    final text = base.textTheme.apply(
      bodyColor: AppColors.textPrimary(isDark),
      displayColor: AppColors.textPrimary(isDark),
    );
    final radius12 = BorderRadius.circular(Radii.sm);
    final radius16 = BorderRadius.circular(Radii.md);

    OutlineInputBorder outline(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: radius16,
      borderSide: BorderSide(color: c, width: w),
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.scaffoldBg(isDark),
      canvasColor: AppColors.surface(isDark),
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      // Native-feeling navigation on each platform.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: brand,
      ),
      textTheme: text.copyWith(
        headlineMedium: text.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        headlineSmall: text.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
        titleLarge: text.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        labelLarge: text.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.scaffoldBg(isDark),
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary(isDark),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        iconTheme: IconThemeData(color: AppColors.textPrimary(isDark)),
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary(isDark),
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: AppColors.surface(isDark),
        indicatorColor: AppColors.primary.withValues(alpha: 0.18),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardBg(isDark),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
          side: BorderSide(color: AppColors.cardBorder(isDark)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: brand,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: radius16),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brand,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: radius16),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: brand,
          minimumSize: const Size(64, 48),
          side: BorderSide(color: brand.withValues(alpha: 0.6)),
          shape: RoundedRectangleBorder(borderRadius: radius16),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: brand,
          shape: RoundedRectangleBorder(borderRadius: radius12),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: radius12),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.inputFill(isDark),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: outline(AppColors.inputBorder(isDark)),
        enabledBorder: outline(AppColors.inputBorder(isDark)),
        focusedBorder: outline(brand, 1.6),
        errorBorder: outline(AppColors.error),
        focusedErrorBorder: outline(AppColors.error, 1.6),
        labelStyle: TextStyle(color: AppColors.textSecondary(isDark)),
        hintStyle: TextStyle(color: AppColors.textMuted(isDark)),
        prefixIconColor: brand,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.cardBg(isDark),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.xl),
        ),
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary(isDark),
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        contentTextStyle: TextStyle(
          color: AppColors.textSecondary(isDark),
          fontSize: 14.5,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColors.cardBg(isDark),
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: AppColors.cardBg(isDark),
        showDragHandle: false,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xxl)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? RailPalette.nightRaised : RailPalette.night,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
        actionTextColor: AppColors.accent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: radius16),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: brand,
        textColor: AppColors.textPrimary(isDark),
        shape: RoundedRectangleBorder(borderRadius: radius16),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.cardBorder(isDark),
        thickness: 1,
        space: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? Colors.white
              : (isDark ? RailPalette.textOnNightMuted : Colors.white),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? brand
              : (isDark ? RailPalette.nightLine : RailPalette.lineStrong),
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.inputFill(isDark),
        selectedColor: brand.withValues(alpha: 0.16),
        side: BorderSide(color: AppColors.cardBorder(isDark)),
        shape: const StadiumBorder(),
        labelStyle: TextStyle(
          color: AppColors.textPrimary(isDark),
          fontWeight: FontWeight.w600,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: brand,
        linearTrackColor: brand.withValues(alpha: 0.15),
        circularTrackColor: Colors.transparent,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: brand,
        unselectedLabelColor: AppColors.textMuted(isDark),
        indicatorColor: brand,
        dividerColor: Colors.transparent,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? RailPalette.nightRaised : RailPalette.night,
          borderRadius: radius12,
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColors.cardBg(isDark),
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: isDark
            ? RailPalette.nightRaised
            : AppColors.primaryDark,
        headerForegroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.xl),
        ),
        todayBorder: BorderSide(color: brand),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        iconColor: brand,
        collapsedIconColor: AppColors.textMuted(isDark),
        shape: const RoundedRectangleBorder(side: BorderSide.none),
        collapsedShape: const RoundedRectangleBorder(side: BorderSide.none),
      ),
    );
  }
}

// ─── Reusable widgets ───────────────────────────────────────────────────────

/// Full-width call-to-action with the brand signal gradient.
class PrimaryButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;
  final double height;
  final Gradient? gradient;

  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.loading = false,
    this.height = 54,
    this.gradient,
  });

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final enabled = widget.onPressed != null && !widget.loading;
    final gradient = widget.gradient ?? RailGradients.brand;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: AnimatedScale(
        scale: _down && enabled ? 0.97 : 1,
        duration: Motion.of(context, Motion.fast),
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.base),
          width: double.infinity,
          height: widget.height,
          decoration: BoxDecoration(
            gradient: enabled ? gradient : null,
            color: enabled
                ? null
                : (isDark ? RailPalette.nightRaised : RailPalette.lineStrong),
            borderRadius: BorderRadius.circular(Radii.md),
            boxShadow: enabled
                ? Shadows.glow(
                    gradient.colors.first,
                    strength: isDark ? .4 : .3,
                  )
                : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.md),
              onTap: enabled
                  ? () {
                      HapticFeedback.lightImpact();
                      widget.onPressed!();
                    }
                  : null,
              onHighlightChanged: (v) => setState(() => _down = v),
              child: Center(
                child: widget.loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.icon != null) ...[
                            Icon(
                              widget.icon,
                              size: 20,
                              color: enabled
                                  ? Colors.white
                                  : AppColors.textMuted(isDark),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Flexible(
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: enabled
                                    ? Colors.white
                                    : AppColors.textMuted(isDark),
                                fontWeight: FontWeight.w800,
                                fontSize: 15.5,
                                letterSpacing: 0.1,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Standard surface card: soft elevation in light mode, hairline in dark.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final double radius;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.borderColor,
    this.onTap,
    this.gradient,
    this.radius = Radii.lg,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final r = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: Shadows.card(isDark),
      ),
      child: Material(
        color: gradient == null ? AppColors.cardBg(isDark) : null,
        type: gradient == null
            ? MaterialType.canvas
            : MaterialType.transparency,
        shape: RoundedRectangleBorder(
          borderRadius: r,
          side: BorderSide(
            color:
                borderColor ??
                (isDark
                    ? AppColors.darkCardBorder.withValues(alpha: 0.8)
                    : AppColors.lightCardBorder.withValues(alpha: 0.7)),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: gradient == null
              ? null
              : BoxDecoration(gradient: gradient, borderRadius: r),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: padding ?? const EdgeInsets.all(Space.lg),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Small tinted status pill.
class StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 11,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Top bars ───────────────────────────────────────────────────────────────

/// Header backdrop shared by every top bar: the night-sky gradient with
/// aurora glows and a signal hairline. Use as `flexibleSpace`.
class NavBackdrop extends StatelessWidget {
  final double radius;
  final bool animated;
  const NavBackdrop({super.key, this.radius = 26, this.animated = true});

  @override
  Widget build(BuildContext context) {
    return AuroraHeader(
      radius: radius,
      compact: true,
      sceneOpacity: animated ? 1 : 0.6,
      interactive: false,
    );
  }
}

/// Frosted square icon button for headers (optionally with a status dot).
class NavAction extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool dot;
  final Color? color;

  const NavAction({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.dot = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    Widget btn = _Frost(
      radius: 14,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: SizedBox(
          width: 40,
          height: 40,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 20, color: color ?? Colors.white),
              if (dot)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      shape: BoxShape.circle,
                      boxShadow: Shadows.glow(AppColors.gold, strength: .8),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (tooltip != null) btn = Tooltip(message: tooltip!, child: btn);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: btn,
      ),
    );
  }
}

/// Frosted pill for headers: credits, language, guide…
class NavPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? iconColor;
  final Color? tint;
  final VoidCallback? onTap;

  const NavPill({
    super.key,
    required this.label,
    this.icon,
    this.iconColor,
    this.tint,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: _Frost(
          radius: Radii.pill,
          tint: tint,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 15, color: iconColor ?? Colors.white),
                    const SizedBox(width: 5),
                  ],
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      letterSpacing: 0.2,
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

/// Credits pill used in headers. Turns amber with a "Buy" hint at zero.
class NavCreditPill extends StatelessWidget {
  final int credits;
  final VoidCallback? onTap;
  const NavCreditPill({super.key, required this.credits, this.onTap});

  @override
  Widget build(BuildContext context) {
    final zero = credits <= 0;
    final c = zero ? AppColors.warning : AppColors.gold;
    return NavPill(
      icon: Icons.bolt_rounded,
      iconColor: c,
      tint: c,
      label: zero ? '0 • Buy' : '$credits',
      onTap: onTap,
    );
  }
}

/// Frosted-glass container used by header controls.
class _Frost extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color? tint;
  const _Frost({required this.child, required this.radius, this.tint});

  @override
  Widget build(BuildContext context) {
    final t = tint;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(
        color: t != null
            ? t.withValues(alpha: 0.55)
            : Colors.white.withValues(alpha: 0.16),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: t != null
              ? t.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.10),
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      ),
    );
  }
}

/// The app mark.
class AppBrandIcon extends StatelessWidget {
  final double size;
  const AppBrandIcon({super.key, this.size = 40});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .3),
      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      boxShadow: Shadows.glow(AppColors.primary, strength: .35),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size * .3),
      child: Image.asset(
        'assets/icons/app_icon.jpg',
        width: size,
        height: size,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      ),
    ),
  );
}

class NavLogo extends StatelessWidget {
  final IconData icon;
  final double size;
  const NavLogo({super.key, this.icon = Icons.train_rounded, this.size = 38});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: AppBrandIcon(size: size),
      ),
    );
  }
}

/// Top bar used across secondary screens: one consistent look everywhere.
///
/// * [icon] shows the app mark in the leading slot (tab screens).
/// * With no [leading] or [icon], a frosted back button appears when the
///   screen can be popped.
/// * [subtitleWidget] replaces [subtitle] for richer status lines.
class GradientAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;
  final IconData? icon;
  final List<Widget>? actions;
  final Widget? leading;
  final PreferredSizeWidget? bottom;

  const GradientAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleWidget,
    this.icon,
    this.actions,
    this.leading,
    this.bottom,
  });

  static const double _toolbar = 66;

  @override
  Size get preferredSize =>
      Size.fromHeight(_toolbar + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    Widget? lead = leading;
    if (lead == null && icon != null && !canPop) {
      lead = NavLogo(icon: icon!);
    } else if (lead == null && canPop) {
      lead = NavAction(
        icon: isIOS
            ? Icons.arrow_back_ios_new_rounded
            : Icons.arrow_back_rounded,
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onTap: () => Navigator.maybePop(context),
      );
    }

    return AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Colors.white,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      iconTheme: const IconThemeData(color: Colors.white),
      actionsIconTheme: const IconThemeData(color: Colors.white),
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      toolbarHeight: _toolbar,
      centerTitle: false,
      flexibleSpace: const NavBackdrop(),
      leading: lead,
      leadingWidth: lead == null ? 0 : 56,
      titleSpacing: lead == null ? 20 : 8,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          if (subtitleWidget != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: subtitleWidget!,
            )
          else if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
      actions: [...?actions, const SizedBox(width: 10)],
      bottom: bottom,
    );
  }
}
