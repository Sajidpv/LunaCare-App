/// All movement in the app. Every duration comes from here, so that "reduce motion" on the
/// phone or in the browser turns all of it off at once.
library;

import 'package:material_ui/material_ui.dart';

abstract final class Motion {
  /// Presses, chips, switches.
  static const quick = Duration(milliseconds: 140);

  /// Sheets and pages (the web app's `rise`, 220 ms).
  static const page = Duration(milliseconds: 220);

  /// Cards coming in, one after another.
  static const card = Duration(milliseconds: 280);
  static const stagger = Duration(milliseconds: 40);

  /// The cycle ring and the Weave (450 ms in the web app).
  static const draw = Duration(milliseconds: 450);
  static const curve = Curves.easeOutCubic;

  static bool reduced(BuildContext context) => MediaQuery.disableAnimationsOf(context);

  /// [d], or zero when she has asked for less movement.
  static Duration of(BuildContext context, Duration d) => reduced(context) ? Duration.zero : d;
}

/// Runs [builder] once from 0 to 1 when first shown: the ring, bars, the Weave.
class DrawIn extends StatelessWidget {
  const DrawIn({super.key, required this.builder, this.duration = Motion.draw});
  final Duration duration;
  final Widget Function(BuildContext context, double t) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: Motion.reduced(context) ? 1 : 0, end: 1),
    duration: Motion.of(context, duration),
    curve: Motion.curve,
    builder: (context, t, _) => builder(context, t),
  );
}

/// A card's entrance: fades in while rising 12 px. [index] delays it a little after the one
/// before; anything past the sixth, which is off screen, comes in at once.
class Reveal extends StatelessWidget {
  const Reveal({super.key, this.index = 0, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context) || index > 5) return child;
    final delay = Motion.stagger * index;
    final total = Motion.card + delay;
    final curve = Interval(delay.inMilliseconds / total.inMilliseconds, 1, curve: Motion.curve);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: curve,
      child: child,
      builder: (context, t, child) => Opacity(
        // Fully in: no layer is kept.
        opacity: t,
        child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child),
      ),
    );
  }
}

/// Opens and closes a part of a page (details, chips that show a choice).
class Expand extends StatelessWidget {
  const Expand({super.key, required this.open, required this.child});
  final bool open;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = Motion.of(context, Motion.page);
    final content = open ? child : const SizedBox(width: double.infinity);
    // AnimatedSize with no duration marks itself for layout while it is being laid out.
    if (duration == Duration.zero) return content;
    return AnimatedSize(duration: duration, curve: Motion.curve, alignment: Alignment.topCenter, child: content);
  }
}

/// Swaps one value for another with a short fade, for example the word in a card.
class Swap extends StatelessWidget {
  const Swap({super.key, required this.id, required this.child, this.alignment = AlignmentDirectional.topStart});

  /// Changes when the content does.
  final Object id;
  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.of(context, Motion.quick),
    layoutBuilder: (current, previous) => Stack(alignment: alignment, children: [...previous, ?current]),
    child: KeyedSubtree(key: ValueKey(id), child: child),
  );
}
