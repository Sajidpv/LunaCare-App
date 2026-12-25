/// Port of src/app/learn/page.tsx: a few short articles. They say only what the app already
/// states, with the source.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/navigation.dart';
import '../../app/page.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import '../cup/guide_link.dart';

/// Title, text and source of each.
const _articles = <(String, List<String>, String?)>[
  ('learn.cycleTitle', ['learn.cycle'], 'learn.cycleSource'),
  ('learn.firstTitle', ['first.gaps', 'first.range', 'first.bag', 'first.change', 'first.adult', 'first.doctor'], 'learn.firstSource'),
  ('learn.doctorTitle', ['learn.doctor'], null),
  ('body.chart', ['body.caution', 'body.learnMucus', 'body.how', 'body.learnWhy'], null),
  ('peri.title', ['peri.age', 'peri.learn'], null),
];

class LearnPage extends StatelessWidget {
  const LearnPage({super.key});

  @override
  Widget build(BuildContext context) {
    final discreet = context.session.prefs.discreet;
    return LcPage(
      title: context.t('learn.title'),
      children: [
        Muted(context.t('learn.review')),
        for (final (i, (title, text, source)) in _articles.indexed)
          Section(
            index: i,
            panel: true,
            title: context.t(title),
            children: [
              Points([for (final key in text) context.t(key)]),
              if (source != null) Muted(context.t(source), small: true),
            ],
          ),
        Padding(
          padding: const EdgeInsets.only(top: Space.s8),
          child: Links(
            children: [
              // In discreet mode the guide opens only from Kit.
              if (!discreet) const GuideLink(),
              LcButton(context.t('set.about'), href: Routes.about, onTap: () => context.open(Routes.about)),
            ],
          ),
        ),
      ],
    );
  }
}
