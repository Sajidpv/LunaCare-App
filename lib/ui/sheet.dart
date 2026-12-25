/// The bottom sheet and the question sheet (`<Sheet>`, `<Confirm>`).
library;

import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import 'controls.dart';
import 'icons.g.dart';
import 'motion.dart';
import 'tokens.dart';

/// Shows [body] in a sheet from the bottom; in the middle on a wide screen. Back, Esc, a tap
/// outside and the X close it. [body] gets the sheet's own context: close with
/// `Navigator.pop(context, result)`.
///
/// What the page provides through InheritedWidget or BlocProvider *above the router* (session,
/// toasts, words) is there inside too. A page's own cubit is not: pass it on with
/// BlocProvider.value.
Future<T?> showLcSheet<T>(BuildContext context, {required String title, required WidgetBuilder body}) => showGeneralDialog<T>(
  context: context,
  useRootNavigator: true,
  barrierDismissible: true,
  barrierLabel: context.t('action.close'),
  barrierColor: const Color.fromRGBO(40, 8, 28, 0.55),
  transitionDuration: Motion.of(context, Motion.page),
  pageBuilder: (context, _, _) => LcSheet(title: title, body: body),
  transitionBuilder: (context, a, _, child) {
    final t = CurvedAnimation(parent: a, curve: Curves.easeOut, reverseCurve: Curves.easeIn);
    return FadeTransition(
      opacity: Tween(begin: 0.4, end: 1.0).animate(t),
      child: AnimatedBuilder(
        animation: t,
        child: child,
        builder: (_, child) => Transform.translate(offset: Offset(0, 24 * (1 - t.value)), child: child),
      ),
    );
  },
);

class LcSheet extends StatelessWidget {
  const LcSheet({super.key, required this.title, required this.body});
  final String title;
  final WidgetBuilder body;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final media = MediaQuery.of(context);
    final wide = context.isWide;
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Align(
        alignment: wide ? Alignment.center : Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: Space.content, maxHeight: (media.size.height - media.viewInsets.bottom) * 0.92),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: wide ? const BorderRadius.all(Radii.sheet) : const BorderRadius.vertical(top: Radii.sheet),
              boxShadow: [cssShadow(-8, 32, 0, const Color.fromRGBO(61, 22, 48, 0.24))],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Semantics(
                role: SemanticsRole.dialog,
                scopesRoute: true,
                namesRoute: true,
                explicitChildNodes: true,
                label: title,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Space.gutter, Space.s3, Space.s2, Space.s2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Space.s3,
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: Space.s3),
                              child: Semantics(header: true, child: Text(title, style: context.type.heading)),
                            ),
                          ),
                          LcButton.icon(LcIcons.x, label: context.t('action.close'), onTap: () => Navigator.pop(context)),
                        ],
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(Space.gutter, Space.s2, Space.gutter, Space.s6 + (wide ? 0 : media.padding.bottom)),
                        child: Builder(builder: body),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Children of a sheet or form, 16 apart (`.sheetBody`, `.form`).
class FormColumn extends StatelessWidget {
  const FormColumn({super.key, required this.children, this.gap = Space.s4});
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, spacing: gap, children: children);
}

/// Asks before something that cannot be undone. True only when she says yes.
Future<bool> askLc(BuildContext context, {required String title, required String body, required String confirm, bool danger = false}) async =>
    await showLcSheet<bool>(
      context,
      title: title,
      body: (context) => FormColumn(
        children: [
          Text(body),
          ActionRow(
            children: [
              LcButton(context.t('action.cancel'), onTap: () => Navigator.pop(context, false)),
              LcButton(confirm, kind: danger ? ButtonKind.warn : ButtonKind.primary, onTap: () => Navigator.pop(context, true)),
            ],
          ),
        ],
      ),
    ) ??
    false;
