import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Lays a soft accent outline over a card and pulses it twice when [blink] is
/// called, to say "this is the one you asked for". With animations turned off
/// the outline holds steady for the same time instead.
class AttentionBlink extends StatefulWidget {
  final Widget child;

  const AttentionBlink({super.key, required this.child});

  @override
  State<AttentionBlink> createState() => AttentionBlinkState();
}

class AttentionBlinkState extends State<AttentionBlink>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
    // Keep the full time when animations are off: the steady outline needs it.
    animationBehavior: AnimationBehavior.preserve,
  );

  /// Starts the pulse, from the beginning if one is already running.
  void blink() => _pulse.forward(from: 0);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final steady = MediaQuery.disableAnimationsOf(context);
    return Stack(
      // The card gets the same constraints it would have without the Stack.
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (context, _) {
                if (!_pulse.isAnimating) return const SizedBox.shrink();
                // Two humps: up, down, up, down.
                final strength = steady
                    ? 1.0
                    : math.sin(_pulse.value * 2 * math.pi).abs();
                return Container(
                  key: const Key('attentionGlow'),
                  // The margin and corners of the cards this sits on.
                  margin:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: .06 * strength),
                    border: Border.all(
                      color: AppColors.accent.withValues(alpha: .8 * strength),
                      width: 1.5,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
