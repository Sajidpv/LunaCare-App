/// Port of src/app/weeks/labour/page.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../app/routes.dart';
import '../../core/i18n.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import 'common.dart';

class LabourPage extends StatelessWidget {
  const LabourPage({super.key});

  @override
  Widget build(BuildContext context) => PregPage(
    parent: Routes.weeks,
    title: context.t('pg.labour'),
    children: [
      Section(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s1),
            child: Bullets([for (var n = 1; n <= 4; n++) context.t('pg.lab$n')]),
          ),
          Text(context.t('pg.labNote')),
          Text(context.t('pg.labWaters'), style: context.type.strong),
          Text(context.t('pg.doNotWait'), style: context.type.strong),
          const CallButtons(),
        ],
      ),
    ],
  );
}
