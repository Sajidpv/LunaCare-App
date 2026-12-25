/// Two parts of the visits and contacts screens that the shared controls do not have:
/// `.rowButton`, and a field with a `<datalist>` of suggestions.
library;

import 'package:material_ui/material_ui.dart';

import '../../ui/controls.dart';
import '../../ui/local_state.dart';
import '../../ui/tokens.dart';

/// A whole row that opens something: [title], with each of [subs] under it.
class RowButton extends StatelessWidget {
  const RowButton({super.key, required this.title, this.subs = const [], required this.onTap});
  final String title;
  final List<String> subs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    shrink: false,
    radius: Radii.cell,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Space.tap),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title),
            for (final sub in subs)
              if (sub.isNotEmpty) Text(sub, style: context.type.sub.copyWith(color: context.colors.muted)),
          ],
        ),
      ),
    ),
  );
}

/// A field that offers what she has written before. Anything else may still be typed.
class SuggestField extends StatefulWidget {
  const SuggestField({super.key, required this.label, required this.value, required this.suggestions, required this.onChanged, this.maxLength});
  final String label;

  /// What the field starts with; it keeps its own text afterwards.
  final String value;
  final List<String> suggestions;
  final ValueChanged<String> onChanged;
  final int? maxLength;

  @override
  State<SuggestField> createState() => _SuggestFieldState();
}

class _SuggestFieldState extends LocalState<SuggestField> {
  late final _text = own(TextEditingController(text: widget.value));
  late final _focus = own(FocusNode());

  @override
  Widget view(BuildContext context) => FieldFrame(
    label: widget.label,
    child: LayoutBuilder(
      builder: (context, box) => RawAutocomplete<String>(
        textEditingController: _text,
        focusNode: _focus,
        optionsBuilder: (typed) {
          final q = typed.text.trim().toLowerCase();
          return [
            for (final s in widget.suggestions)
              if (s != typed.text && s.toLowerCase().contains(q)) s,
          ];
        },
        onSelected: widget.onChanged,
        fieldViewBuilder: (context, controller, focus, _) => MergeSemantics(
          child: Semantics(
            label: widget.label,
            child: TextField(
              controller: controller,
              focusNode: focus,
              onChanged: widget.onChanged,
              inputFormatters: [if (widget.maxLength != null) Utf16LengthLimit(widget.maxLength!)],
              enableIMEPersonalizedLearning: false,
              style: context.type.body.copyWith(color: context.colors.ink),
              decoration: const InputDecoration(),
            ),
          ),
        ),
        optionsViewBuilder: (context, select, options) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            color: context.colors.surface,
            elevation: 4,
            borderRadius: const BorderRadius.all(Radii.control),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth, maxHeight: 240),
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: [
                  for (final option in options)
                    InkWell(
                      onTap: () => select(option),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: Space.s3),
                        child: Text(option, style: context.type.body.copyWith(color: context.colors.ink)),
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
