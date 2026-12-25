/// Port of src/components/contra/Worried.tsx: what can still be done after unprotected sex.
/// No dose, brand or price.
library;

import 'package:flutter/widgets.dart';

import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/contra.dart';
import '../../domain/gates.dart';
import '../../ui/layout.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';

/// Works out afterSex itself.
Future<void> showWorriedSheet(BuildContext context) => showLcSheet<void>(context, title: context.t('ec.row'), body: (_) => const _Worried());

class _Worried extends StatelessWidget {
  const _Worried();

  @override
  Widget build(BuildContext context) {
    final AppSession(:data, :profile, :today) = context.session;
    // Sex notes say nothing to someone who may not see them.
    final after = adultGate(profile, today) == Gate.ok || profile.showIntimacy ? afterSex(data, profile, today) : null;
    final found = after?.risk == null ? null : ecStep(diffDays(today, after!.risk!));
    final step = found?.step ?? EcStep.soon;
    String date() => formatDate(after!.testFrom, context.lang);
    return FormColumn(
      children: [
        Text(step == EcStep.over ? context.t('ec.late', {'date': date()}) : context.t('ec.${step.name}'), style: context.type.strong),
        if (found?.lastDay ?? false) Text(context.t('ec.lastDay')),
        if (step != EcStep.over) Text(context.t('ec.kinds')),
        Text(context.t('ec.tell')),
        Text(context.t('ec.notRegular')),
        Panel(warn: true, children: [Text(context.t('ec.consent'))]),
        if (after != null) ...[
          Text(context.t('ec.test', {'date': date()})),
          if (after.pill) Text(context.t('ec.irregular')),
          if (after.spotting) Text(context.t('ec.spotting')),
        ],
        Text(context.t('ec.testMore')),
        Text(context.t('contra.never100'), style: context.type.small),
      ],
    );
  }
}
