/// Port of src/app/settings/page.tsx. A list of sections, each opening its own view (the part
/// of the address after #). Stored values are read as text and changed only through Edit,
/// then Save or Cancel.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/navigation.dart';
import '../../app/page.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../ui/icons.g.dart';
import '../../ui/layout.dart';
import '../../ui/sheet.dart';
import 'settings_view_model.dart';
import 'views/backup.dart';
import 'views/cycle_view.dart';
import 'views/display_view.dart';
import 'views/erase_view.dart';
import 'views/install_help.dart';
import 'views/preg_settings.dart';
import 'views/privacy_view.dart';
import 'views/profile_view.dart';
import 'views/reminders.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.view});

  /// 'privacy' and so on; '' is the list. An unknown one shows the list.
  final String view;

  /// The view last opened from the list: back on the list, its row has the focus again, so
  /// that a keyboard or screen reader goes on from there.
  static String? _from;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => SettingsViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<SettingsViewModel, SettingsState>(
      builder: (context, state) {
        final open = _view(context, state);
        if (open == null) return _list(context, state);
        final (title, body) = open;
        // A key for each view: it starts at the top, with nothing left from another.
        return LcPage(
          key: ValueKey(view),
          title: title,
          parent: Routes.settings,
          children: [Semantics(container: true, explicitChildNodes: true, label: title, child: body)],
        );
      },
    ),
  );

  (String, Widget)? _view(BuildContext context, SettingsState s) => switch (view) {
    'profile' => (context.t('set.profile'), const ProfileView()),
    'cycle' => (context.t('set.cycle'), const CycleView()),
    'pregnancy' when s.pregnancy => (context.t('set.pregPages'), const PregSettings()),
    'display' => (context.t('set.display'), const DisplayView()),
    'privacy' => (context.t('set.privacy'), const PrivacyView()),
    'reminders' => (context.t('rem.title'), const RemindersView()),
    'backup' => (context.t('backup.title'), FormColumn(children: [const MakeBackup(), Heading(context.t('backup.restore')), const RestoreBackup()])),
    'install' => (context.t('install.title'), const InstallHelp()),
    'erase' => (context.t('set.deleteAll'), const EraseView()),
    _ => null,
  };

  Widget _list(BuildContext context, SettingsState s) {
    Widget view(String id, String title, LcIcons icon, [String? sub]) => TestId(
      'row-$id',
      key: Key('row-$id'),
      child: _Returning(
        id: id,
        builder: (node) => NavRow(
          icon: icon,
          title: title,
          sub: sub,
          focusNode: node,
          onTap: () {
            _from = id;
            context.open(Routes.settingsView(id));
          },
        ),
      ),
    );
    Widget page(String path, String title, LcIcons icon) => NavRow(icon: icon, title: title, href: path, onTap: () => context.open(path));
    final backup = s.lastBackup == null ? context.t('backup.never') : context.t('backup.last', {'date': formatDate(s.lastBackup!, context.lang)});
    final groups = [
      (
        'set.aboutYou',
        [
          view('profile', context.t('set.profile'), LcIcons.user, '${s.name}, ${context.t('stage.${s.stage.name}')}'),
          view('cycle', context.t('set.cycle'), LcIcons.repeat),
          if (s.method) page(Routes.method, context.t('set.contra'), LcIcons.heartPulse),
          if (s.pregnancy) view('pregnancy', context.t('set.pregPages'), LcIcons.baby),
        ],
      ),
      (
        'set.careGroup',
        [
          page(Routes.visits, context.t('nav.visits'), LcIcons.clipboardList),
          page(Routes.contacts, context.t('nav.contacts'), LcIcons.phone),
          page(Routes.learn, context.t('set.learn'), LcIcons.bookOpen),
        ],
      ),
      (
        'set.appGroup',
        [
          view('display', context.t('set.display'), LcIcons.languages, s.lang == Lang.ml ? 'മലയാളം' : 'English'),
          view('privacy', context.t('set.privacy'), LcIcons.lock, context.t(s.pinOn ? 'set.pinIsOn' : 'set.pinIsOff')),
          view('reminders', context.t('rem.title'), LcIcons.bell, context.t('set.remSummary')),
          view('backup', context.t('backup.title'), LcIcons.archive, backup),
          view('install', context.t('install.title'), LcIcons.download, context.t('set.installSummary')),
          page(Routes.about, context.t('set.about'), LcIcons.info),
          view('erase', context.t('set.deleteAll'), LcIcons.trash2),
        ],
      ),
    ];
    return LcPage(
      title: context.t('settings.title'),
      children: [
        for (final (i, (title, rows)) in groups.indexed)
          Section(
            index: i,
            title: context.t(title),
            children: [LcList(children: rows)],
          ),
      ],
    );
  }
}

/// Takes the focus when the list is in front again after [id] was opened from it.
class _Returning extends StatefulWidget {
  const _Returning({required this.id, required this.builder});
  final String id;
  final Widget Function(FocusNode node) builder;

  @override
  State<_Returning> createState() => _ReturningState();
}

class _ReturningState extends State<_Returning> {
  final _node = FocusNode();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!(ModalRoute.isCurrentOf(context) ?? true) || SettingsPage._from != widget.id) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false) || SettingsPage._from != widget.id) return;
      SettingsPage._from = null;
      _node.requestFocus();
    });
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_node);
}
