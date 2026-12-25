/// At the top of Kit's supplies: what she uses, the boil and replacement rows, the guide.
/// Port of src/components/prod/KitProducts.tsx (its GuideLink is in features/cup).
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../domain/products.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import '../cup/guide_link.dart';
import 'what_i_use.dart';

class KitProducts extends StatelessWidget {
  const KitProducts({super.key});

  @override
  Widget build(BuildContext context) {
    final AppSession(:data, :profile, :today) = context.session;
    final products = profile.products;
    final replace = [
      for (final p in products?.using ?? const <ProductId>[])
        if (switch (p) {
              ProductId.cup => products?.cup?.replaceOn,
              ProductId.cloth || ProductId.underwear => products?.washable?[p]?.replaceOn,
              _ => null,
            }
            case final date? when replaceSoon(date, today))
          (p: p, date: date),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s3,
      children: [
        const WhatIUse(),
        if (boilDue(data, profile, today))
          // `.headRow`: the button goes under the words when there is no room.
          TestId(
            'boil',
            key: const Key('boil'),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Space.s2,
              runSpacing: Space.s2,
              children: [
                Text(context.t('prod.boil')),
                LcButton(
                  context.t('prod.boilDone'),
                  onTap: () => unawaited(
                    context.save([
                      Put(
                        profile.copyWith(
                          products: () => products!.copyWith(cup: () => (products.cup ?? const CupInfo()).copyWith(boiledOn: () => today)),
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        for (final (:p, :date) in replace)
          Panel(
            warn: true,
            children: [
              Text(context.t('prod.replaceSoon', {'name': context.t('prod.${p.name}'), 'date': formatDate(date, context.lang)})),
            ],
          ),
        const Links(children: [GuideLink()]),
      ],
    );
  }
}

class SettingsProducts extends StatelessWidget {
  const SettingsProducts({super.key});

  @override
  Widget build(BuildContext context) {
    final discreet = context.session.prefs.discreet;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s3,
      children: [
        const WhatIUse(),
        // In discreet mode the guide opens only from Kit.
        if (!discreet) const Links(children: [GuideLink()]),
      ],
    );
  }
}
