/// Port of src/components/prod/KitProducts.tsx GuideLink.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/navigation.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../domain/products.dart';
import '../../ui/controls.dart';

class GuideLink extends StatelessWidget {
  const GuideLink({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final full = cupMode(session.profile, session.today) == CupMode.full || session.profile.stage == Stage.pregnant;
    // At its own width, also in a column that stretches its children.
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: LcButton(context.t(full ? 'prod.guideCup' : 'prod.guideTeen'), kind: ButtonKind.plain, href: Routes.cup, onTap: () => context.open(Routes.cup)),
    );
  }
}
