/// Goes on every view that shows an estimate. Port of src/components/Safety.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/age.dart';
import '../../domain/models.dart';
import '../../ui/layout.dart';

String safetyText(BuildContext context) {
  final AppSession(:profile, :today) = context.session;
  if (profile.stage == Stage.pregnant) return context.t('estimate.safetyPreg');
  return context.t(profile.stage == Stage.firstPeriods || isMinor(profile, today) ? 'estimate.safetyYoung' : 'estimate.safety');
}

class Safety extends StatelessWidget {
  const Safety({super.key, this.text});
  final String? text;

  @override
  Widget build(BuildContext context) => TestId('safety', child: Muted(text ?? safetyText(context), small: true));
}
