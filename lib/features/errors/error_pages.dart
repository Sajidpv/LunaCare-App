/// 404 and 403.
library;

import 'dart:ui' show SemanticsRole;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/page.dart';
import '../../app/routes.dart';
import '../../core/i18n.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/motion.dart';
import '../../ui/tokens.dart';

/// Shown for any address the app does not have, before the welcome steps too. It repeats
/// nothing of the address, which anyone could have written.
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});
  @override
  Widget build(BuildContext context) => _Message(title: context.t('notfound.title'), back: context.t('notfound.back'));
}

/// The address `/403`, which the server's 403 answer also shows.
class ForbiddenScreen extends StatelessWidget {
  const ForbiddenScreen({super.key});
  @override
  Widget build(BuildContext context) => _Message(title: context.t('forbidden.title'), body: context.t('forbidden.body'), back: context.t('forbidden.back'));
}

/// In place of a page this profile may not see, inside the app's frame. [reason] is a key.
class ForbiddenPage extends StatelessWidget {
  const ForbiddenPage({super.key, required this.reason});
  final String reason;
  @override
  Widget build(BuildContext context) => LcPage(title: context.t(reason), children: const []);
}

class _Message extends StatelessWidget {
  const _Message({required this.title, this.body, required this.back});
  final String title;
  final String? body;
  final String back;

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.bg,
    // `<main>`, as around every page.
    child: Semantics(
      role: SemanticsRole.main,
      container: true,
      explicitChildNodes: true,
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.isWide ? Space.wideContent : Space.content),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: Space.s12, horizontal: Space.gutter),
              // The whole width, so that the words start at the left as they do on the web.
              child: SizedBox(
                width: double.infinity,
                child: Reveal(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Space.s4,
                    children: [
                      Heading(title, style: context.type.title, level: 1),
                      if (body != null) Text(body!),
                      LcButton(back, href: Routes.today, onTap: () => context.go(Routes.today)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
