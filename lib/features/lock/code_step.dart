/// Shows a recovery code once and asks for its last group, before anything is changed.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../data/crypto.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/paths.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';

class CodeStep extends StatefulWidget {
  const CodeStep({super.key, required this.code, required this.busy, required this.onDone, required this.onCancel});
  final String code;
  final bool busy;
  final VoidCallback onDone;
  final VoidCallback onCancel;
  @override
  State<CodeStep> createState() => _CodeStepState();
}

class _CodeStepState extends LocalState<CodeStep> {
  late final _typed = quiet('');
  late final _wrong = local(false);

  void _done() {
    if (normalizeRecoveryCode(_typed.value) != widget.code.substring(widget.code.length - 4)) {
      _wrong.value = true;
    } else {
      widget.onDone();
    }
  }

  @override
  Widget view(BuildContext context) {
    final c = context.colors;
    return FormColumn(
      children: [
        Heading(context.t('code.title')),
        Points([context.t('code.keep')]),
        CustomPaint(
          foregroundPainter: DashedBorder(color: c.control, radius: Radii.control),
          child: Container(
            padding: const EdgeInsets.all(Space.s4),
            decoration: BoxDecoration(color: c.sunk, borderRadius: const BorderRadius.all(Radii.control)),
            // Read out as words; a selectable text is otherwise announced as an empty field.
            child: Semantics(
              identifier: 'recovery-code',
              label: formatRecoveryCode(widget.code),
              excludeSemantics: true,
              child: SelectableText(
                formatRecoveryCode(widget.code),
                key: const Key('recovery-code'),
                textAlign: TextAlign.center,
                style: context.type.body.copyWith(
                  color: c.ink,
                  fontSize: 22,
                  height: 1.6,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.76,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: _typed,
          builder: (context, typed, _) => LcField(
            label: context.t('code.confirm'),
            value: typed,
            maxLength: 8,
            capitals: TextCapitalization.characters,
            error: _wrong.value ? context.t('code.mismatch') : null,
            onChanged: (v) => _typed.value = v,
          ),
        ),
        if (widget.busy) Semantics(liveRegion: true, child: Text(context.t('lock.working'))),
        ActionRow(
          children: [
            LcButton(context.t('action.cancel'), onTap: widget.busy ? null : widget.onCancel),
            LcButton(context.t('code.done'), kind: ButtonKind.primary, onTap: widget.busy ? null : _done),
          ],
        ),
      ],
    );
  }
}
