/// Nothing leaves without a tap, and she sees and can edit the exact text first.
/// Port of `ShareSheet` of src/components/Share.tsx.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/i18n.dart';
import '../../platform/device.dart';
import '../../ui/controls.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';

/// [onUsed] is called when she shares or copies. Done when the sheet is closed.
Future<void> showShareSheet(BuildContext context, {required String initial, String? note, VoidCallback? onUsed}) => showLcSheet<void>(
  context,
  title: context.t('share.title'),
  body: (_) => _ShareBody(initial: initial, note: note, onUsed: onUsed),
);

class _ShareBody extends StatefulWidget {
  const _ShareBody({required this.initial, this.note, this.onUsed});
  final String initial;
  final String? note;
  final VoidCallback? onUsed;

  @override
  State<_ShareBody> createState() => _ShareBodyState();
}

class _ShareBodyState extends LocalState<_ShareBody> {
  late final _text = local(widget.initial);
  late final _copied = local(false);
  // The system's share sheet is offered until it turns out that there is none.
  late final _canShare = local(true);

  Future<void> _share() async {
    widget.onUsed?.call();
    final there = await Device.instance.shareText(_text.value);
    if (!there && mounted) _canShare.value = false;
  }

  Future<void> _copy() async {
    widget.onUsed?.call();
    try {
      await Device.instance.copy(_text.value);
      if (mounted) _copied.value = true;
    } on Object {
      // The browser refused: nothing is said to be copied.
    }
  }

  @override
  Widget view(BuildContext context) => FormColumn(
    children: [
      if (widget.note case final note?) Text(note),
      LcField(
        label: context.t('share.preview'),
        value: _text.value,
        maxLength: 2000,
        lines: 3,
        onChanged: (v) {
          _text.value = v;
          _copied.value = false;
        },
      ),
      if (_copied.value) Semantics(liveRegion: true, child: Text(context.t('share.copied'))),
      ActionRow(
        children: [
          if (_canShare.value) LcButton(context.t('share.system'), kind: ButtonKind.primary, onTap: _share),
          // The app link, not wa.me, so health text never sits in a web address.
          LcButton(
            context.t('share.whatsapp'),
            onTap: () {
              widget.onUsed?.call();
              unawaited(Device.instance.openLink(Uri.parse('whatsapp://send?text=${Uri.encodeComponent(_text.value)}')));
            },
          ),
          LcButton(context.t('share.copy'), onTap: _copy),
        ],
      ),
    ],
  );
}
