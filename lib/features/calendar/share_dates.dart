/// Port of `ShareDates` of src/components/Share.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../domain/next_text.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../shared/safety.dart';
import '../shared/share_sheet.dart';

class ShareDates extends StatelessWidget {
  const ShareDates({super.key, required this.window});
  final ({ISODate center, ISODate from, ISODate to}) window;

  @override
  Widget build(BuildContext context) {
    // Both are read here: a tap may not listen to her data.
    final discreet = context.session.prefs.discreet;
    final safety = safetyText(context);
    return Links(
      children: [
        LcButton(
          context.t('share.button'),
          onTap: () {
            final words = context.t(discreet ? 'share.textDiscreet' : 'share.text', nextWords(window, context.lang));
            showShareSheet(context, initial: '$words\n$safety');
          },
        ),
      ],
    );
  }
}
