/// Making and restoring a backup file. Used by Settings and by the welcome steps, so nothing
/// here needs a profile. Port of src/components/Backup.tsx.
library;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../data/backup.dart';
import '../../../data/store.dart';
import '../../../platform/device.dart';
import '../../../ui/controls.dart';
import '../../../ui/icons.g.dart';
import '../../../ui/layout.dart';
import '../../../ui/motion.dart';
import '../../../ui/sheet.dart';
import '../../../ui/tokens.dart';
import 'pin_settings.dart' show cryptoAvailable;

class MakeBackupState extends Equatable {
  const MakeBackupState({this.passphrase = '', required this.plain, required this.canEncrypt, this.error, this.status, this.busy = false});
  final String passphrase;
  final bool plain;
  final bool canEncrypt;

  /// Translation keys.
  final String? error;
  final String? status;
  final bool busy;

  MakeBackupState copyWith({String? passphrase, bool? plain, String? Function()? error, String? Function()? status, bool? busy}) => MakeBackupState(
    passphrase: passphrase ?? this.passphrase,
    plain: plain ?? this.plain,
    canEncrypt: canEncrypt,
    error: error == null ? this.error : error(),
    status: status == null ? this.status : status(),
    busy: busy ?? this.busy,
  );

  @override
  List<Object?> get props => [passphrase, plain, canEncrypt, error, status, busy];
}

class MakeBackupCubit extends Cubit<MakeBackupState> {
  MakeBackupCubit(this._store, {bool? canEncrypt, this._now = DateTime.now, this.iterations})
    : super(MakeBackupState(plain: !(canEncrypt ?? cryptoAvailable()), canEncrypt: canEncrypt ?? cryptoAvailable()));
  final LunaStore _store;
  final DateTime Function() _now;

  /// Lowered only by tests; null is the real count.
  final int? iterations;

  void typePassphrase(String v) => emit(state.copyWith(passphrase: v));

  void setPlain(bool on) {
    if (state.canEncrypt) emit(state.copyWith(plain: on));
  }

  Future<void> make() async {
    if (state.busy) return;
    final plain = state.plain;
    if (!plain && state.passphrase.length < minPassphrase) return emit(state.copyWith(error: () => 'backup.short'));
    emit(state.copyWith(busy: true, error: () => null, status: () => 'lock.working'));
    try {
      // Milliseconds, as the web app's toISOString writes it.
      final exportedAt = DateTime.fromMillisecondsSinceEpoch(_now().millisecondsSinceEpoch, isUtc: true).toIso8601String();
      final file = await createBackup(
        _store.state.data,
        _store.state.prefs,
        passphrase: plain ? null : state.passphrase,
        exportedAt: exportedAt,
        iterations: iterations ?? _store.iterations,
      );
      LockHold.hold();
      // False: she closed the share sheet, so there is no backup to speak of.
      if (!await Device.instance.saveFile(backupFileName(todayLocal(_now())), file, 'application/json')) {
        if (!isClosed) emit(state.copyWith(busy: false, status: () => null));
        return;
      }
      await _store.setPrefs((p) => p.copyWith(lastBackupAt: () => exportedAt));
      if (!isClosed) emit(state.copyWith(busy: false, passphrase: '', status: () => 'backup.saved'));
    } on Object {
      if (!isClosed) emit(state.copyWith(busy: false, status: () => 'pin.failed'));
    }
  }
}

class MakeBackup extends StatelessWidget {
  const MakeBackup({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => MakeBackupCubit(context.read<LunaStore>()),
    child: BlocBuilder<MakeBackupCubit, MakeBackupState>(
      builder: (context, s) {
        final cubit = context.read<MakeBackupCubit>();
        final store = context.watch<SessionCubit>().state.store;
        final last = DateTime.tryParse(store.prefs.lastBackupAt ?? '');
        final privateNotes =
            !store.prefs.discreet &&
            (store.data.profiles.any((p) => p.contra != null) || store.data.logs.any((l) => l.intimacy != null || l.sex != null || l.ec != null));
        return FormColumn(
          children: [
            Points([context.t('backup.intro')], icon: LcIcons.info),
            if (!s.plain) Steps([context.t('backup.s1'), context.t('backup.s2'), context.t('backup.s3')]),
            Muted(
              last == null
                  ? context.t('backup.never')
                  : context.t('backup.last', {'date': formatDate(todayLocal(last.toLocal()), context.strings.lang, DateStyle.dayMonthYear)}),
            ),
            if (!s.plain) ...[
              LcField(
                key: const Key('passphrase'),
                label: context.t('backup.passphrase'),
                value: s.passphrase,
                error: s.error == null ? null : context.t(s.error!),
                obscure: true,
                onChanged: cubit.typePassphrase,
              ),
              Muted(context.t('backup.passphraseHint')),
            ],
            LcSwitch(label: context.t('backup.plain'), value: s.plain, onChanged: cubit.setPlain),
            if (s.plain)
              Reveal(
                child: Panel(warn: true, children: [Text('${context.t('backup.plainWarn')}${privateNotes ? ' ${context.t('backup.plainPrivate')}' : ''}')]),
              ),
            LcButton(context.t('backup.make'), kind: ButtonKind.primary, onTap: s.busy ? null : cubit.make),
            if (s.status != null) Semantics(liveRegion: true, child: Text(context.t(s.status!))),
          ],
        );
      },
    ),
  );
}

class RestoreBackupState extends Equatable {
  const RestoreBackupState({this.text, this.passphrase = '', this.needPass = false, this.parsed, this.message, this.field = ''});

  /// The chosen file.
  final String? text;
  final String passphrase;
  final bool needPass;
  final BackupRead? parsed;

  /// A translation key; [field] is the place in the file it names.
  final String? message;
  final String field;

  RestoreBackupState copyWith({
    String? Function()? text,
    String? passphrase,
    bool? needPass,
    BackupRead? Function()? parsed,
    String? Function()? message,
    String? field,
  }) => RestoreBackupState(
    text: text == null ? this.text : text(),
    passphrase: passphrase ?? this.passphrase,
    needPass: needPass ?? this.needPass,
    parsed: parsed == null ? this.parsed : parsed(),
    message: message == null ? this.message : message(),
    field: field ?? this.field,
  );

  @override
  List<Object?> get props => [text, passphrase, needPass, parsed, message, field];
}

class RestoreBackupCubit extends Cubit<RestoreBackupState> {
  RestoreBackupCubit(this._store, {this._now = DateTime.now}) : super(const RestoreBackupState());
  final LunaStore _store;
  final DateTime Function() _now;

  void typePassphrase(String v) => emit(state.copyWith(passphrase: v));

  Future<void> choose() async {
    final String? content;
    try {
      // A huge file is given as a too long text, never loaded into memory.
      content = await Device.instance.pickTextFile(maxBytes: maxBackupBytes);
    } on Object {
      if (!isClosed) emit(const RestoreBackupState(message: 'backup.notJson'));
      return;
    }
    // She closed the picker: what was there stays.
    if (content == null || isClosed) return;
    emit(RestoreBackupState(text: content));
    await _read(content);
  }

  Future<void> open() async {
    if (state.passphrase.isEmpty || state.text == null) return;
    await _read(state.text!, state.passphrase);
  }

  Future<void> _read(String content, [String? secret]) async {
    emit(state.copyWith(message: () => 'lock.working'));
    final result = await parseBackup(content, today: todayLocal(_now()), passphrase: secret);
    // Another file may have been chosen meanwhile.
    if (isClosed || state.text != content) return;
    switch (result) {
      case BackupRead():
        emit(state.copyWith(message: () => null, parsed: () => result));
      case BackupRefused(reason: BackupError.needPassphrase):
        emit(state.copyWith(message: () => null, needPass: true));
      case BackupRefused(:final reason, :final field):
        emit(state.copyWith(message: () => 'backup.${reason == BackupError.wrongPassphrase ? 'wrong' : reason.name}', field: field ?? ''));
    }
  }

  void _done(bool ok) {
    if (isClosed) return;
    if (!ok) return emit(state.copyWith(message: () => 'pin.failed'));
    emit(state.copyWith(text: () => null, parsed: () => null, message: () => 'backup.restored'));
  }

  Future<void> replace() async {
    final parsed = state.parsed;
    if (parsed == null) return;
    final profiles = parsed.data.profiles;
    final active = profiles.where((p) => p.id == parsed.prefs.activeProfileId).firstOrNull ?? profiles.firstOrNull;
    _done(
      await _store.replaceAll(parsed.data, parsed.prefs.copyWith(onboarded: profiles.isNotEmpty, activeProfileId: active == null ? null : () => active.id)),
    );
  }

  Future<void> add() async {
    final parsed = state.parsed;
    if (parsed == null) return;
    final merged = addAsNewProfiles(_store.state.data, parsed.data);
    if (merged == null) return emit(state.copyWith(message: () => 'backup.tooMany'));
    _done(await _store.replaceAll(merged, _store.state.prefs));
  }
}

class RestoreBackup extends StatelessWidget {
  const RestoreBackup({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => RestoreBackupCubit(context.read<LunaStore>()),
    child: BlocBuilder<RestoreBackupCubit, RestoreBackupState>(
      builder: (context, s) {
        final cubit = context.read<RestoreBackupCubit>();
        final empty = context.watch<SessionCubit>().state.store.data.profiles.isEmpty;
        final parsed = s.parsed;
        return FormColumn(
          children: [
            // `.filePick`: the label, and under it the button that opens the phone's picker.
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.s2,
              children: [
                ExcludeSemantics(child: Text(context.t('backup.choose'), style: context.type.strong)),
                LcButton(context.t('backup.choose'), onTap: cubit.choose),
              ],
            ),
            if (s.needPass && parsed == null && s.text != null) ...[
              LcField(
                key: const Key('file-passphrase'),
                label: context.t('backup.filePass'),
                value: s.passphrase,
                obscure: true,
                onChanged: cubit.typePassphrase,
                onSubmitted: (_) => cubit.open(),
              ),
              LcButton(context.t('backup.open'), onTap: s.passphrase.isEmpty ? null : cubit.open),
            ],
            if (parsed != null)
              Reveal(
                child: FormColumn(
                  children: [
                    Text(context.t('backup.counts', backupCounts(parsed.data))),
                    if (!empty) Text(context.t('backup.first')),
                    LcButton(
                      context.t('backup.replace'),
                      kind: ButtonKind.primary,
                      onTap: () async {
                        if (empty ||
                            await askLc(
                              context,
                              danger: true,
                              title: context.t('backup.replace'),
                              body: context.t('backup.replaceAsk'),
                              confirm: context.t('backup.replace'),
                            )) {
                          await cubit.replace();
                        }
                      },
                    ),
                    if (!empty) LcButton(context.t('backup.addNew'), onTap: cubit.add),
                  ],
                ),
              ),
            if (s.message != null) Semantics(liveRegion: true, child: Text(context.t(s.message!, {'field': s.field}))),
          ],
        );
      },
    ),
  );
}
