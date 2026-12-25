/// Shared by Food and Movement: src/components/Guide.tsx. The gate is here, so a direct link
/// shows no more than the menu. Also the plain bulleted and numbered lists of the guides.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/navigation.dart';
import '../../app/page.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/bodysigns.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';

class Guide extends StatelessWidget {
  const Guide({super.key, required this.title, required this.content});
  final String title;

  /// Called for [BodyMode.adult] and [BodyMode.teen] only.
  final List<Widget> Function(BodyMode mode) content;

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final mode = visibleContent(session.profile, session.today).mode;
    return LcPage(
      title: context.t(title),
      parent: Routes.signs,
      children: [
        ...switch (mode) {
          BodyMode.pregnant => [
            Panel(children: [Text(context.t('signs.pregnant'))]),
          ],
          BodyMode.off => [Text(context.t('signs.offIntro'))],
          BodyMode.adult || BodyMode.teen => content(mode),
        },
        Padding(
          padding: const EdgeInsets.only(top: Space.s8),
          child: Links(
            children: [LcButton(context.t('signs.open'), href: Routes.signs, onTap: () => context.open(Routes.signs))],
          ),
        ),
      ],
    );
  }
}

/// A plain `<ul>` or, with [numbered], `<ol>`: the marker hangs in [indent]. The margins
/// around the list are the caller's.
class Bullets extends StatelessWidget {
  const Bullets(this.items, {super.key, this.indent = 40, this.gap = 0, this.numbered = false});
  final List<Widget> items;
  final double indent;
  final double gap;
  final bool numbered;

  @override
  Widget build(BuildContext context) {
    // The height of one line, so that a dot sits level with the first one.
    final body = context.type.body;
    final line = MediaQuery.textScalerOf(context).scale(body.fontSize!) * body.height!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        for (final (i, item) in items.indexed)
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: indent,
                  child: ExcludeSemantics(
                    child: numbered
                        ? Padding(
                            padding: const EdgeInsets.only(right: Space.s1),
                            child: Text('${i + 1}.', textAlign: TextAlign.end, maxLines: 1, softWrap: false),
                          )
                        : SizedBox(
                            height: line,
                            child: Align(
                              // The dot ends a little before the text, and stays inside a narrow indent.
                              alignment: Alignment.centerRight,
                              child: Container(
                                width: 6,
                                height: 6,
                                margin: const EdgeInsets.only(right: 9),
                                decoration: BoxDecoration(color: DefaultTextStyle.of(context).style.color, shape: BoxShape.circle),
                              ),
                            ),
                          ),
                  ),
                ),
                Expanded(child: item),
              ],
            ),
          ),
      ],
    );
  }
}
