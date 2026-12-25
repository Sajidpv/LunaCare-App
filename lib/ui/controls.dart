/// Buttons, chips and fields: components/ui/index.tsx and ui.module.css.
///
/// Fields take a value and `onChanged`, as in the web app; none of them keeps the answer.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/i18n.dart';
import '../domain/models.dart';
import 'icons.g.dart';
import 'local_state.dart';
import 'motion.dart';
import 'paths.dart';
import 'tokens.dart';

/// Anything that can be tapped: keyboard, focus ring, screen reader, and a slight press.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.child,
    this.label,
    this.radius = Radii.pill,
    this.selected,
    this.toggled,
    this.href,
    this.shrink = true,
    this.focusNode,
    this.expanded,
    this.checked,
  });

  /// Null: shown at half strength and cannot be used.
  final VoidCallback? onTap;
  final Widget child;

  /// Said in place of the words inside.
  final String? label;
  final Radius radius;
  final bool? selected;
  final bool? toggled;

  /// The address it leads to, given when the web app had a link here: it is then announced as
  /// one and can be opened in another tab. [onTap] still does the opening.
  final String? href;

  /// Off for rows and cards as wide as the page.
  final bool shrink;
  final FocusNode? focusNode;

  /// For a row that opens more under it (`<summary>`).
  final bool? expanded;

  /// Given, it is said as a check box.
  final bool? checked;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends LocalState<Pressable> {
  late final _down = local(false);
  late final _ring = local(false);

  @override
  Widget view(BuildContext context) {
    final on = widget.onTap != null;
    Widget child = widget.label == null ? widget.child : ExcludeSemantics(child: widget.child);
    if (_ring.value) {
      child = CustomPaint(foregroundPainter: _FocusRing(context.colors.primary, widget.radius), child: child);
    }
    return Semantics(
      container: true,
      button: widget.href == null && widget.checked == null,
      checked: widget.checked,
      link: widget.href != null,
      linkUrl: widget.href == null ? null : Uri.parse(widget.href!),
      enabled: on,
      label: widget.label,
      selected: widget.selected,
      toggled: widget.toggled,
      expanded: widget.expanded,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        enabled: on,
        focusNode: widget.focusNode,
        mouseCursor: on ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onShowFocusHighlight: (v) => _ring.value = v,
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap?.call())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: widget.onTap,
          onTapDown: on ? (_) => _down.value = true : null,
          onTapUp: on ? (_) => _down.value = false : null,
          onTapCancel: on ? () => _down.value = false : null,
          child: AnimatedScale(
            scale: _down.value && widget.shrink ? 0.97 : 1,
            duration: Motion.of(context, Motion.quick),
            curve: Motion.curve,
            child: Opacity(opacity: on ? 1 : 0.5, child: child),
          ),
        ),
      ),
    );
  }
}

/// `outline: 2px solid var(--primary); outline-offset: 2px`
class _FocusRing extends CustomPainter {
  const _FocusRing(this.color, this.radius);
  final Color color;
  final Radius radius;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius((Offset.zero & size).inflate(3), radius + const Radius.circular(3)),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );

  @override
  bool shouldRepaint(_FocusRing old) => old.color != color;
}

enum ButtonKind { outline, primary, plain, warn, icon }

/// `<Button>`, and `<Link className={buttonClass()}>` with [href].
class LcButton extends StatelessWidget {
  const LcButton(
    this.text, {
    super.key,
    required this.onTap,
    this.kind = ButtonKind.outline,
    this.wide = false,
    this.href,
    this.leading,
    this.trailing,
    this.label,
    this.minHeight = Space.tap,
    this.textStyle,
    this.color,
    this.edged = false,
  }) : icon = null;

  /// A round button with only an icon, so [label] is needed.
  const LcButton.icon(LcIcons this.icon, {super.key, required this.onTap, required String this.label, this.href, this.color})
    : text = '',
      kind = ButtonKind.icon,
      wide = false,
      leading = null,
      trailing = null,
      minHeight = Space.tap,
      textStyle = null,
      edged = false;

  final String text;
  final LcIcons? icon;
  final VoidCallback? onTap;
  final ButtonKind kind;
  final bool wide;
  final String? href;
  final Widget? leading;
  final Widget? trailing;
  final String? label;
  final double minHeight;
  final TextStyle? textStyle;

  /// Text and border, where the ground needs it: buttons on a yellow panel, or in the toast.
  final Color? color;

  /// `.warnPanel button`: on a yellow panel a plain button has an edge in its own ink.
  final bool edged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (ground, edge, ink) = switch (kind) {
      ButtonKind.outline => (null, color ?? c.control, color ?? c.ink),
      ButtonKind.primary => (c.primary, c.primary, c.onPrimary),
      ButtonKind.plain => (null, edged ? color ?? c.primary : Colors.transparent, color ?? c.primary),
      ButtonKind.warn => (c.warn, c.warn, c.warnInk),
      ButtonKind.icon => (null, Colors.transparent, color ?? c.ink),
    };
    final side = switch (kind) {
      ButtonKind.plain => Space.s2,
      ButtonKind.icon => 0.0,
      _ => Space.s4,
    };
    final style = DefaultTextStyle.of(context).style.merge(textStyle).copyWith(color: ink, fontWeight: FontWeight.w600);
    return Pressable(
      onTap: onTap,
      label: label,
      href: href,
      child: Container(
        width: wide ? double.infinity : null,
        constraints: BoxConstraints(minHeight: minHeight, minWidth: Space.tap),
        padding: EdgeInsets.symmetric(horizontal: side, vertical: kind == ButtonKind.icon ? 0 : Space.s2),
        decoration: BoxDecoration(
          color: ground,
          border: Border.all(color: edge),
          borderRadius: const BorderRadius.all(Radii.pill),
          boxShadow: kind == ButtonKind.primary ? c.panelShadow : null,
        ),
        child: DefaultTextStyle(
          style: style,
          textAlign: TextAlign.center,
          child: Center(
            widthFactor: wide ? null : 1,
            heightFactor: 1,
            child: icon != null
                ? LcIcon(icon!)
                : leading == null && trailing == null
                ? Text(text)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: Space.s2,
                    children: [
                      ?leading,
                      Flexible(child: Text(text)),
                      ?trailing,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// `.actions`: children share the row equally and wrap when narrower than 8rem.
class ActionRow extends StatelessWidget {
  const ActionRow({super.key, required this.children, this.minWidth = 128});
  final List<Widget> children;
  final double minWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final n = children.length;
      final fit = ((box.maxWidth + Space.s2) / (minWidth + Space.s2)).floor().clamp(1, n == 0 ? 1 : n);
      return Column(
        spacing: Space.s2,
        children: [
          for (var i = 0; i < n; i += fit)
            // As tall as the tallest, when one label takes two lines.
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Space.s2,
                children: [for (final child in children.skip(i).take(fit)) Expanded(child: child)],
              ),
            ),
        ],
      );
    },
  );
}

/// `<fieldset>`: a label over chips.
class LcGroup extends StatelessWidget {
  const LcGroup({super.key, required this.label, this.hint, required this.children});
  final String label;
  final String? hint;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: hint == null ? label : '$label. $hint',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: _Label(label, hint: hint)),
        const SizedBox(height: Space.s2),
        Wrap(spacing: Space.s2, runSpacing: Space.s2, children: children),
      ],
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text, {this.hint});
  final String text;
  final String? hint;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: text,
      style: context.type.label,
      children: [
        if (hint != null)
          TextSpan(
            text: '\n$hint',
            style: context.type.small.copyWith(color: context.colors.muted, height: null),
          ),
      ],
    ),
  );
}

class LcChip extends StatelessWidget {
  const LcChip({super.key, required this.on, required this.onTap, this.text, this.child, this.label}) : assert(text != null || child != null);
  final bool on;
  final VoidCallback? onTap;
  final String? text;

  /// In place of [text], for example a face over its word.
  final Widget? child;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = DefaultTextStyle.of(context).style.copyWith(color: on ? c.onPrimary : c.ink, fontWeight: on ? FontWeight.w600 : FontWeight.w400);
    return Pressable(
      onTap: onTap,
      toggled: on,
      label: label,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.quick),
        constraints: const BoxConstraints(minHeight: Space.tap, minWidth: Space.tap),
        padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s2),
        decoration: BoxDecoration(
          color: on ? c.primary : c.primary.withValues(alpha: 0),
          border: Border.all(color: on ? c.primary : c.control),
          borderRadius: const BorderRadius.all(Radii.pill),
        ),
        child: DefaultTextStyle(
          style: style,
          textAlign: TextAlign.center,
          child: Center(widthFactor: 1, heightFactor: 1, child: child ?? Text(text!)),
        ),
      ),
    );
  }
}

/// One value from a short list. With [clearable], a second tap removes the choice.
class Choice<T> extends StatelessWidget {
  const Choice({super.key, required this.label, this.hint, required this.options, required this.value, required this.onChanged, this.clearable = false});
  final String label;
  final String? hint;

  /// Value and words; the words may also be a [Widget].
  final List<(T, Object)> options;
  final T? value;
  final ValueChanged<T?> onChanged;
  final bool clearable;

  @override
  Widget build(BuildContext context) => LcGroup(
    label: label,
    hint: hint,
    children: [
      for (final (v, words) in options)
        LcChip(
          key: ValueKey(v),
          on: value == v,
          text: words is String ? words : null,
          onTap: () => onChanged(clearable && value == v ? null : v),
          child: words is Widget ? words : null,
        ),
    ],
  );
}

/// Any number of values from a list.
class Multi<T> extends StatelessWidget {
  const Multi({super.key, required this.label, this.hint, required this.options, required this.value, required this.onChanged});
  final String label;
  final String? hint;
  final List<(T, Object)> options;
  final List<T> value;
  final ValueChanged<List<T>> onChanged;

  @override
  Widget build(BuildContext context) => LcGroup(
    label: label,
    hint: hint,
    children: [
      for (final (v, words) in options)
        LcChip(
          key: ValueKey(v),
          on: value.contains(v),
          text: words is String ? words : null,
          onTap: () => onChanged(value.contains(v) ? [...value.where((x) => x != v)] : [...value, v]),
          child: words is Widget ? words : null,
        ),
    ],
  );
}

/// A label, a box, and an error said at once by a screen reader.
class FieldFrame extends StatelessWidget {
  const FieldFrame({super.key, required this.label, required this.child, this.error});
  final String label;
  final Widget child;
  final String? error;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExcludeSemantics(child: _Label(label)),
      const SizedBox(height: Space.s2),
      child,
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: Space.s1),
          child: Semantics(
            liveRegion: true,
            child: Text(error!, style: context.type.sub.copyWith(color: context.colors.period)),
          ),
        ),
    ],
  );
}

class LcField extends StatefulWidget {
  const LcField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.error,
    this.maxLength,
    this.lines = 1,
    this.keyboard,
    this.obscure = false,
    this.capitals = TextCapitalization.none,
    this.formatters,
    this.onSubmitted,
    this.autofocus = false,
    this.center = false,
    this.placeholder,
    this.bare = false,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final String? error;
  final int? maxLength;

  /// More than 1: a text area that grows from this many lines.
  final int lines;
  final TextInputType? keyboard;
  final bool obscure;
  final TextCapitalization capitals;
  final List<TextInputFormatter>? formatters;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final bool center;
  final String? placeholder;

  /// Without the label over it (it is still said).
  final bool bare;

  /// Six digits, hidden.
  static LcField pin({
    Key? key,
    required String label,
    required String value,
    String? error,
    required ValueChanged<String> onChanged,
    ValueChanged<String>? onSubmitted,
    bool autofocus = false,
  }) => LcField(
    key: key,
    label: label,
    value: value,
    error: error,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    autofocus: autofocus,
    obscure: true,
    maxLength: 6,
    keyboard: TextInputType.number,
    formatters: [FilteringTextInputFormatter.digitsOnly],
  );

  @override
  State<LcField> createState() => _LcFieldState();
}

class _LcFieldState extends State<LcField> {
  late final _text = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(LcField old) {
    super.didUpdateWidget(old);
    // The owner changed it: cleared after a wrong PIN, or kept within its limits.
    if (widget.value != _text.text) {
      _text.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final input = MergeSemantics(
      child: Semantics(
        label: widget.label,
        child: TextField(
          controller: _text,
          onChanged: widget.onChanged,
          onSubmitted: widget.onSubmitted,
          autofocus: widget.autofocus,
          obscureText: widget.obscure,
          minLines: widget.obscure ? null : widget.lines,
          maxLines: widget.lines == 1 ? 1 : 12,
          keyboardType: widget.keyboard ?? (widget.lines > 1 ? TextInputType.multiline : null),
          textCapitalization: widget.capitals,
          inputFormatters: [...?widget.formatters, if (widget.maxLength != null) Utf16LengthLimit(widget.maxLength!)],
          autocorrect: !widget.obscure,
          enableSuggestions: !widget.obscure,
          enableIMEPersonalizedLearning: false,
          textAlign: widget.center ? TextAlign.center : TextAlign.start,
          style: context.type.body.copyWith(color: context.colors.ink),
          decoration: InputDecoration(
            hintText: widget.placeholder,
            // Only the red edge; the words are under the box.
            error: widget.error == null ? null : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    return widget.bare ? input : FieldFrame(label: widget.label, error: widget.error, child: input);
  }
}

/// The web's `maxlength`, which lib/data/validate.dart also goes by: UTF-16 units, not the
/// letters that are seen (one Malayalam letter with its signs is several). It never keeps
/// half a letter.
class Utf16LengthLimit extends TextInputFormatter {
  const Utf16LengthLimit(this.max);
  final int max;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    if (text.length <= max || text.length < oldValue.text.length) return newValue;
    // Full, and typing on: nothing changes.
    if (oldValue.text.length == max && oldValue.selection.isCollapsed) return oldValue;
    var end = 0;
    for (final letter in text.characters) {
      if (end + letter.length > max) break;
      end += letter.length;
    }
    // A sign typed after the last letter must not take that letter with it.
    if (end < oldValue.text.length && text.startsWith(oldValue.text)) return oldValue;
    return TextEditingValue(
      text: text.substring(0, end),
      selection: TextSelection.collapsed(offset: newValue.selection.extentOffset.clamp(0, end)),
    );
  }
}

/// A box that opens something: a date, a list.
class _PickBox extends StatelessWidget {
  const _PickBox({required this.label, required this.text, required this.icon, required this.onTap, this.error = false});
  final String label;
  final String text;
  final LcIcons icon;
  final VoidCallback? onTap;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      radius: Radii.control,
      shrink: false,
      label: '$label, $text',
      child: Container(
        constraints: const BoxConstraints(minHeight: Space.tap),
        padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: Space.s2),
        decoration: BoxDecoration(
          color: c.sunk,
          border: Border.all(color: error ? c.period : c.control),
          borderRadius: const BorderRadius.all(Radii.control),
        ),
        child: Row(
          children: [
            Expanded(child: Text(text)),
            LcIcon(icon, size: 18),
          ],
        ),
      ),
    );
  }
}

/// `<input type="date">`. [value] is '' or an ISODate. The same calendar on every device.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = '1950-01-01',
    this.max,
    this.error,
    this.clearable = true,
  });
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final ISODate min;
  final ISODate? max;
  final String? error;
  final bool clearable;

  static DateTime _date(ISODate d) => DateTime(int.parse(d.substring(0, 4)), int.parse(d.substring(5, 7)), int.parse(d.substring(8)));

  @override
  Widget build(BuildContext context) {
    final shown = value.isEmpty ? 'dd/mm/yyyy' : '${value.substring(8)}/${value.substring(5, 7)}/${value.substring(0, 4)}';
    Future<void> pick() async {
      final first = _date(min);
      final last = max == null ? DateTime(wallClock().year + 15, 12, 31) : _date(max!);
      var start = value.isEmpty ? wallClock() : _date(value);
      if (start.isBefore(first)) start = first;
      if (start.isAfter(last)) start = last;
      final day = await showDatePicker(context: context, initialDate: start, firstDate: first, lastDate: last);
      if (day != null) onChanged(todayLocal(day));
    }

    return FieldFrame(
      label: label,
      error: error,
      child: Row(
        children: [
          Expanded(
            child: _PickBox(label: label, text: shown, icon: LcIcons.calendarDays, onTap: pick, error: error != null),
          ),
          if (clearable && value.isNotEmpty) LcButton.icon(LcIcons.x, label: '${context.t('action.delete')}, $label', onTap: () => onChanged('')),
        ],
      ),
    );
  }
}

/// `<select>`.
class LcSelect<T> extends StatelessWidget {
  const LcSelect({super.key, required this.label, required this.value, required this.options, required this.onChanged});
  final String label;
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => FieldFrame(
    label: label,
    child: Builder(
      builder: (context) => _PickBox(
        label: label,
        text: options.where((o) => o.$1 == value).firstOrNull?.$2 ?? '',
        icon: LcIcons.chevronDown,
        onTap: () async {
          final box = context.findRenderObject()! as RenderBox;
          final overlay = Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
          final at = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
          // Wrapped in a record: null can be one of the values.
          final picked = await showMenu<(T,)>(
            context: context,
            position: RelativeRect.fromRect(at, Offset.zero & overlay.size),
            initialValue: options.where((o) => o.$1 == value).map((o) => (o.$1,)).firstOrNull,
            constraints: BoxConstraints(minWidth: at.width, maxWidth: at.width, maxHeight: 360),
            color: context.colors.surface,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radii.control)),
            items: [
              for (final (v, text) in options)
                PopupMenuItem(
                  value: (v,),
                  child: Text(text, style: context.type.body.copyWith(color: context.colors.ink)),
                ),
            ],
          );
          if (picked != null) onChanged(picked.$1);
        },
      ),
    ),
  );
}

/// A number with − and + beside it.
class LcStepper extends StatefulWidget {
  const LcStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.step = 1,
    required this.min,
    required this.max,
    this.error,
  });
  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;
  final int step;
  final int min;
  final int max;
  final String? error;

  @override
  State<LcStepper> createState() => _LcStepperState();
}

class _LcStepperState extends LocalState<LcStepper> {
  /// What is being typed. It is put within the limits only when the box is left, so that 28
  /// can be typed where the least is 15; the owner is told a number within them all along.
  late final _typed = local<String?>(null);

  @override
  Widget view(BuildContext context) {
    final LcStepper(:label, :value, :step, :min, :max, :onChanged) = widget;
    void set(int n) {
      _typed.value = null;
      onChanged(n.clamp(min, max));
    }

    return FieldFrame(
      label: label,
      error: widget.error,
      child: Row(
        spacing: Space.s2,
        children: [
          LcButton('−', label: '− $step, $label', onTap: () => set((value ?? min) - step)),
          SizedBox(
            width: 112,
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: (focused) {
                if (!focused) _typed.value = null;
              },
              child: LcField(
                bare: true,
                center: true,
                label: label,
                value: _typed.value ?? (value == null ? '' : '$value'),
                keyboard: TextInputType.number,
                formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                onChanged: (s) {
                  _typed.value = s;
                  onChanged(s.isEmpty ? null : int.parse(s).clamp(min, max));
                },
              ),
            ),
          ),
          LcButton('+', label: '+ $step, $label', onTap: () => set((value ?? min) + step)),
        ],
      ),
    );
  }
}

class LcSwitch extends StatelessWidget {
  const LcSwitch({super.key, required this.label, this.hint, required this.value, required this.onChanged});
  final String label;
  final String? hint;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = Motion.of(context, Motion.quick);
    return Pressable(
      onTap: () => onChanged(!value),
      label: hint == null ? label : '$label. $hint',
      toggled: value,
      radius: Radii.cell,
      shrink: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Space.tap),
        child: Row(
          spacing: Space.s3,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label),
                  if (hint != null) Text(hint!, style: context.type.small.copyWith(color: c.muted)),
                ],
              ),
            ),
            AnimatedContainer(
              duration: d,
              width: 52,
              height: 30,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: value ? c.primary : c.sunk,
                border: Border.all(color: value ? c.primary : c.control),
                borderRadius: const BorderRadius.all(Radii.pill),
              ),
              child: AnimatedAlign(
                duration: d,
                curve: Motion.curve,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(color: value ? c.onPrimary : c.control, shape: BoxShape.circle),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Draws its child again each [every], for a waiting time or a running timer.
class Ticking extends StatefulWidget {
  const Ticking({super.key, this.every = const Duration(milliseconds: 500), required this.builder});
  final Duration every;
  final WidgetBuilder builder;
  @override
  State<Ticking> createState() => _TickingState();
}

class _TickingState extends LocalState<Ticking> {
  late final _count = local(0);
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.every, (_) => _count.value++);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget view(BuildContext context) => widget.builder(context);
}
