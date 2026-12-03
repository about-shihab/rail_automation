import 'dart:ui' as ui;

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

/// Floating frosted dock used as the app's bottom navigation.
///
/// A gradient "signal" capsule glides behind the active destination; badges
/// glow on tabs that need attention. Respects safe areas on iOS (home
/// indicator) and Android (gesture bar), and reduced-motion settings.
class TrainNavigationBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<TrainDestination> destinations;

  const TrainNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  static const double height = 66;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final n = destinations.length;
    final duration = Motion.of(context, Motion.slow);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        6,
        16,
        bottomInset > 0 ? bottomInset : 14,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.xxl),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.14),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Radii.xxl),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              height: height,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isDark
                    ? RailPalette.night.withValues(alpha: 0.82)
                    : Colors.white.withValues(alpha: 0.86),
                borderRadius: BorderRadius.circular(Radii.xxl),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : RailPalette.line,
                ),
              ),
              child: LayoutBuilder(
                builder: (context, c) {
                  final slot = c.maxWidth / n;
                  return Stack(
                    children: [
                      AnimatedPositioned(
                        duration: duration,
                        curve: Curves.easeOutBack,
                        left: slot * selectedIndex,
                        top: 0,
                        bottom: 0,
                        width: slot,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RailGradients.brand,
                              borderRadius: BorderRadius.circular(Radii.xl),
                              boxShadow: Shadows.glow(
                                AppColors.primary,
                                strength: isDark ? .45 : .3,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (var i = 0; i < n; i++)
                            Expanded(
                              child: _DockItem(
                                destination: destinations[i],
                                index: i,
                                selected: i == selectedIndex,
                                isDark: isDark,
                                onTap: () {
                                  if (i != selectedIndex) {
                                    HapticFeedback.selectionClick();
                                  }
                                  onDestinationSelected(i);
                                },
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  final TrainDestination destination;
  final int index;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _DockItem({
    required this.destination,
    required this.index,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  static const _fallbackIcons = [
    Icons.search_rounded,
    Icons.radar_rounded,
    Icons.confirmation_number_outlined,
    Icons.person_outline_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? Colors.white
        : (isDark ? RailPalette.textOnNightMuted : RailPalette.textOnDayMuted);
    final iconWidget =
        (selected ? destination.selectedIcon : null) ??
        destination.icon ??
        Icon(_fallbackIcons[index % _fallbackIcons.length]);

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        highlightShape: BoxShape.rectangle,
        borderRadius: BorderRadius.circular(Radii.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedScale(
                  scale: selected ? 1.08 : 1,
                  duration: Motion.of(context, Motion.base),
                  child: IconTheme(
                    data: IconThemeData(color: fg, size: 22),
                    child: iconWidget,
                  ),
                ),
                if (destination.showBadge)
                  Positioned(
                    top: -3,
                    right: -7,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 10,
                        minHeight: 10,
                      ),
                      padding: destination.badgeText == null
                          ? null
                          : const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: selected ? Colors.white : destination.badgeColor,
                        borderRadius: BorderRadius.circular(Radii.pill),
                        border: Border.all(
                          color: isDark ? RailPalette.night : Colors.white,
                          width: 1.6,
                        ),
                        boxShadow: Shadows.glow(
                          destination.badgeColor,
                          strength: .6,
                        ),
                      ),
                      child: destination.badgeText == null
                          ? null
                          : Text(
                              destination.badgeText!,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: selected
                                    ? destination.badgeColor
                                    : Colors.white,
                              ),
                            ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: Motion.of(context, Motion.base),
              style: DefaultTextStyle.of(context).style.copyWith(
                color: fg,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                letterSpacing: 0.1,
              ),
              child: Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
