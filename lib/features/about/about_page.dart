/// Port of src/app/about/page.tsx. The example to follow for a page: view, view model, words
/// by key, sizes and colours by token, entrances by [Section.index].
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/page.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../platform/device.dart';
import '../../ui/controls.dart';
import '../../ui/icons.g.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import 'about_view_model.dart';

const _sources = [
  (
    'Teede HJ et al. Recommendations From the 2023 International Evidence-based Guideline for the Assessment and Management of Polycystic Ovary Syndrome. J Clin Endocrinol Metab 2023;108(10):2447–2469.',
    '10.1210/clinem/dgad463',
  ),
  (
    'Teede HJ et al. Polyendocrine metabolic ovarian syndrome, the new name for polycystic ovary syndrome. Lancet 2026;407(10545):2329–2339.',
    '10.1016/S0140-6736(26)00717-8',
  ),
];

/// Sources for the pregnancy pages, kept in English.
const _pregSources = [
  'Pregnancy pages: NHS (nhs.uk/pregnancy and Best Start in Life, week by week); RCOG, Your baby’s movements in pregnancy; WHO antenatal care recommendations, 2016.',
  'MoHFW/NHM SBA protocols; ASHA Module 6; NHSRC CHO manual on pregnancy and childbirth; ICMR Standard Treatment Workflow; NHM Td guidelines; PMSMA; ICMR-NIN Dietary Guidelines for Indians 2024.',
  'ASHA and helplines: PIB release 1606212; Kerala ASHA order (ashasoft.kerala.gov.in); Kerala Family Health Centre order 2017; ernakulam.nic.in, sdma.kerala.gov.in and Onmanorama (11 May 2025) for numbers. MoHFW notice on section 22, PC-PNDT Act.',
  'Kerala dish lists, day ideas, local food names and screen wording were written for this app. Nothing here has had clinical review yet.',
];

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => AboutViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<AboutViewModel, AboutState>(
      builder: (context, state) => LcPage(
        title: context.t('about.title'),
        parent: Routes.settings,
        children: [
          Section(
            index: 0,
            warn: true,
            title: context.t('about.emergencyTitle'),
            children: [
              Text(context.t('about.emergency')),
              Links(children: [_call(context, 'about.call112', '112')]),
            ],
          ),
          if (state.pregnant)
            Padding(
              padding: const EdgeInsets.only(top: Space.s8),
              child: Panel(alert: true, children: [Text(context.t('preg.warning'))]),
            ),
          Section(
            index: 1,
            children: [
              Text(context.t('signs.helpline')),
              Links(children: [_call(context, 'signs.call14416', '14416')]),
            ],
          ),
          if (!state.discreet) Section(index: 2, children: [Text(context.t('about.worried'))]),
          Section(
            index: 3,
            children: [
              Text(context.t('about.what')),
              Heading(context.t('about.privacyTitle')),
              Points([context.t('about.privacy'), context.t('privacy.noServer')]),
              Heading(context.t('about.limitsTitle')),
              Points([context.t('pin.limits'), context.t('rem.cannot'), context.t('about.review')], icon: LcIcons.circleAlert),
            ],
          ),
          Section(
            index: 4,
            children: [
              Details(
                summary: context.t('about.sources'),
                children: [
                  for (final (text, doi) in _sources)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(text),
                        LcButton(
                          context.t('about.open'),
                          kind: ButtonKind.plain,
                          href: 'https://doi.org/$doi',
                          onTap: () => Device.instance.openLink(Uri.https('doi.org', '/$doi')),
                        ),
                      ],
                    ),
                  Text(context.t('about.figo')),
                  Text(context.t('about.acog')),
                  Muted(context.t('about.own')),
                  for (final text in _pregSources) Text(text, style: context.type.small),
                ],
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _call(BuildContext context, String key, String number) => LcButton(
    context.t(key),
    href: 'tel:$number',
    onTap: () => Device.instance.openLink(Uri(scheme: 'tel', path: number)),
  );
}
