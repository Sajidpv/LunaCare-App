/// Shared by every pregnancy screen: the danger signs, one tap away and never dismissible.
/// Port of src/components/preg/common.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../app/page.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../domain/visits.dart';
import '../../platform/device.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';

export 'weeks_view_model.dart' show pregnancyNow, viewOf;

/// `tel:` opens only on her tap.
class CallButtons extends StatelessWidget {
  const CallButtons({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final hospital = session.data.contacts
        .where((c) => c.profileId == session.profile.id && c.role == ContactRole.hospital && (c.phone?.isNotEmpty ?? false))
        .firstOrNull;
    Widget call(String words, String href, [ButtonKind kind = ButtonKind.outline]) =>
        LcButton(words, kind: kind, wide: true, href: href, onTap: () => Device.instance.openLink(Uri.parse(href)));
    return FormColumn(
      gap: Space.s2,
      children: [
        call(context.t('pg.call108'), 'tel:108', ButtonKind.warn),
        call(context.t('pg.call112'), 'tel:112'),
        if (hospital != null) call(context.t('pg.call', {'name': hospital.name}), telHref(hospital.phone!)),
      ],
    );
  }
}

/// `ul` of the web app: a disc in a 40 px margin before each line.
class Bullets extends StatelessWidget {
  const Bullets(this.items, {super.key});
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize ?? 16) * (style.height ?? 1.5625);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in items)
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 40,
                  height: line,
                  child: Align(
                    alignment: const Alignment(0.45, 0),
                    child: SizedBox.square(
                      dimension: 6,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: style.color, shape: BoxShape.circle),
                      ),
                    ),
                  ),
                ),
                Expanded(child: Text(item)),
              ],
            ),
          ),
      ],
    );
  }
}

class _DangerList extends StatelessWidget {
  const _DangerList();

  @override
  Widget build(BuildContext context) {
    Widget strong(String key) => Text(context.t(key), style: context.type.strong);
    // 32 around a list: the sheet's gap of 16 and the list's own margin.
    Widget list(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s4),
      child: child,
    );
    return FormColumn(
      children: [
        Heading(context.t('pg.goNow')),
        list(Bullets([for (var n = 1; n <= 8; n++) context.t('pg.danger$n')])),
        strong('pg.ambulance'),
        const CallButtons(),
        Heading(context.t('pg.todayTitle')),
        Text(context.t('pg.todayList')),
        Text(context.t('pg.mood')),
        strong('pg.anyway'),
      ],
    );
  }
}

/// The pinned "When to call" card. It has no margin of its own: the web app puts 8 above it,
/// which the place that uses it adds where nothing larger is already there.
class WhenToCall extends StatelessWidget {
  const WhenToCall({super.key, this.label});

  /// In place of the usual words.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final discreet = context.session.prefs.discreet;
    final Widget words = label != null
        ? Text(label!)
        : discreet
        ? Text(context.t('pg.pinnedDiscreet'))
        : Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: context.t('pg.whenTitle'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                TextSpan(text: ' ${context.t('pg.pinned')}'),
              ],
            ),
          );
    return TestId(
      'when-to-call',
      child: Pressable(
        onTap: () => showLcSheet<void>(context, title: context.t('pg.whenTitle'), body: (_) => const _DangerList()),
        radius: Radii.panel,
        shrink: false,
        child: Panel(
          alert: true,
          padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: Space.s2),
          // `font: inherit` on the web's button: only the first words are bold here.
          children: [DefaultTextStyle.merge(style: const TextStyle(fontWeight: FontWeight.w400), child: words)],
        ),
      ),
    );
  }
}

/// A pregnancy page: the bar and the danger signs at the top. Who may open it is decided by
/// `forbiddenReason` in app/routes.dart, so the page is not built for another stage.
class PregPage extends StatelessWidget {
  const PregPage({super.key, required this.title, this.parent = Routes.today, required this.children});
  final String title;
  final String parent;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LcPage(title: title, parent: parent, children: [const WhenToCall(), ...children]);
}
