import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/tokens.dart';

/// Hero call-to-action for the journey planner: a glowing signal-gradient
/// bar with an icon well, label and an arrow that nudges forward on press.
class JourneySearchButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final bool loading;
  final VoidCallback? onPressed;

  const JourneySearchButton({
    super.key,
    required this.label,
    required this.icon,
    this.loading = false,
    this.onPressed,
  });

  @override
  State<JourneySearchButton> createState() => _JourneySearchButtonState();
}

class _JourneySearchButtonState extends State<JourneySearchButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.loading;
    final fast = Motion.of(context, Motion.fast);
    final r = BorderRadius.circular(Radii.lg);

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: AnimatedScale(
        scale: _pressed && enabled ? .975 : 1,
        duration: fast,
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.base),
          constraints: const BoxConstraints(minHeight: 60),
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: enabled
                ? RailGradients.brand
                : const LinearGradient(
                    colors: [Color(0xFF5F6F86), Color(0xFF4A586C)],
                  ),
            boxShadow: enabled
                ? Shadows.glow(RailPalette.emerald, strength: .38)
                : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: r,
              onHighlightChanged: (v) => setState(() => _pressed = v),
              onTap: enabled
                  ? () {
                      HapticFeedback.mediumImpact();
                      widget.onPressed!();
                    }
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(Radii.sm),
                      ),
                      child: widget.loading
                          ? const Padding(
                              padding: EdgeInsets.all(9),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(widget.icon, size: 21, color: Colors.white),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        widget.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .1,
                        ),
                      ),
                    ),
                    AnimatedSlide(
                      offset: Offset(_pressed && enabled ? 0.15 : 0, 0),
                      duration: fast,
                      child: const Icon(
                        Icons.arrow_forward_rounded,
                        size: 22,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 4),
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
