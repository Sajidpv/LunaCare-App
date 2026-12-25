/// The rules of `LogEntrySheet` of src/app/contacts/page.tsx: what she told, and heard.
library;

import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/session.dart';
import '../../core/ids.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../domain/visits.dart';

class AshaForm extends Equatable {
  const AshaForm({
    required this.date,
    required this.contactId,
    required this.type,
    required this.told,
    required this.advised,
    required this.next,
    required this.informed,
    this.moved = const [],
  });
  final String date;

  /// '' for nobody.
  final String contactId;
  final AshaType type;
  final String told;
  final String advised;
  final String next;
  final bool informed;

  /// Things to tell that were copied into [told]: removed when the entry is saved.
  final List<String> moved;

  static ISODate maxDate(ISODate today) => '${int.parse(today.substring(0, 4)) + 5}-12-31';

  bool valid(ISODate today) => date.isNotEmpty && date.compareTo(today) <= 0 && (next.isEmpty || next.compareTo(maxDate(today)) <= 0);

  AshaForm copyWith({String? date, String? contactId, AshaType? type, String? told, String? advised, String? next, bool? informed, List<String>? moved}) =>
      AshaForm(
        date: date ?? this.date,
        contactId: contactId ?? this.contactId,
        type: type ?? this.type,
        told: told ?? this.told,
        advised: advised ?? this.advised,
        next: next ?? this.next,
        informed: informed ?? this.informed,
        moved: moved ?? this.moved,
      );

  @override
  List<Object?> get props => [date, contactId, type, told, advised, next, informed, moved];
}

class AshaViewModel extends Cubit<AshaForm> {
  AshaViewModel(AppSession session, {this.entry})
    : super(
        AshaForm(
          date: entry?.date ?? session.today,
          contactId:
              entry?.contactId ?? session.data.contacts.where((c) => c.profileId == session.profile.id && c.role == ContactRole.asha).firstOrNull?.id ?? '',
          type: entry?.type ?? AshaType.told,
          told: entry?.told ?? '',
          advised: entry?.advised ?? '',
          next: session.data.plans.where((p) => p.id == entry?.planId).firstOrNull?.start ?? '',
          informed: entry?.informed ?? false,
        ),
      );

  final AshaEntry? entry;

  void set(AshaForm Function(AshaForm f) edit) => emit(edit(state));

  void moveToTold(AskItem ask) {
    final told = [state.told, ask.text].where((s) => s.isNotEmpty).join('\n');
    set((f) => f.copyWith(told: told.substring(0, min(told.length, Limits.note)), moved: [...f.moved, ask.id]));
  }

  List<Op> save(AppSession session, {required String appointment}) {
    final f = state;
    final data = session.data;
    final profileId = session.profile.id;
    final link = linkedPlan(data.plans, entry?.planId, f.next.isEmpty ? null : (date: f.next, title: appointment, profileId: profileId), newId);
    String? text(String s) => s.trim().isEmpty ? null : s.trim();
    final value = AshaEntry(
      id: entry?.id ?? newId(),
      profileId: profileId,
      date: f.date,
      type: f.type,
      // A contact deleted since is left out.
      contactId: data.contacts.any((c) => c.profileId == profileId && c.id == f.contactId) ? f.contactId : null,
      told: text(f.told),
      advised: text(f.advised),
      informed: f.informed ? true : null,
      planId: link.planId,
    );
    return [
      Put(value),
      ...link.ops,
      for (final a in data.asks)
        if (f.moved.contains(a.id)) Remove(Kind.asks, a.id),
    ];
  }

  /// The entry and its appointment.
  List<Op> remove(AppData data) => [Remove(Kind.ashaLog, entry!.id), ...linkedPlan(data.plans, entry!.planId, null, newId).ops];
}
