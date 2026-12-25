/// The optional welcome questions, only those that fit the stage and age. Port of
/// src/components/WelcomeExtras.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../core/i18n.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../daily/time_field.dart';
import 'welcome_view_model.dart';

class WelcomeExtras extends StatelessWidget {
  const WelcomeExtras({super.key, required this.stage, required this.adult, required this.today, required this.value, required this.onChanged});
  final Stage stage;
  final bool adult;
  final ISODate today;
  final Extra value;
  final ValueChanged<Extra> onChanged;

  @override
  Widget build(BuildContext context) {
    String optional(String key) => context.t('ob.optional', {'label': context.t(key)});
    return FormColumn(
      gap: Space.s2,
      children: [
        if (stage != Stage.pregnant)
          LcSwitch(
            label: optional('ob.pcos'),
            value: value.pcos,
            onChanged: (v) => onChanged(value.copyWith(pcos: v)),
          ),
        if (stage == Stage.cycling && adult) ...[
          LcSwitch(
            label: optional('ob.peri'),
            value: value.peri,
            onChanged: (v) => onChanged(value.copyWith(peri: v)),
          ),
          LcSelect<MethodId?>(
            label: optional('ob.method'),
            value: value.method,
            options: [(null, context.t('ob.methodNone')), for (final m in MethodId.values) (m, context.t('contra.m.${wireOf(m)}'))],
            onChanged: (m) => onChanged(value.copyWith(method: () => m)),
          ),
          if (value.method != null)
            DateField(
              label: optional('ob.since'),
              value: value.since,
              max: today,
              onChanged: (v) => onChanged(value.copyWith(since: v)),
            ),
        ],
        if (stage != Stage.pregnant)
          Multi<ProductId>(
            label: optional('ob.products'),
            value: value.products,
            options: [for (final p in ProductId.values) (p, context.t('prod.${wireOf(p)}'))],
            onChanged: (v) => onChanged(value.copyWith(products: v)),
          ),
        LcField(
          label: optional('ob.medicine'),
          value: value.medicine,
          maxLength: Limits.name,
          onChanged: (v) => onChanged(value.copyWith(medicine: v)),
        ),
        if (value.medicine.trim().isNotEmpty)
          TimeField(
            label: optional('ob.time'),
            value: value.time,
            onChanged: (v) => onChanged(value.copyWith(time: v)),
          ),
      ],
    );
  }
}
