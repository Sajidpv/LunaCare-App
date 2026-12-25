/// Her contacts and what she told them. Part of src/app/contacts/page.tsx.
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../domain/models.dart';
import '../../domain/visits.dart';

class ContactsState extends Equatable {
  const ContactsState({required this.mine, required this.others, required this.log});
  final List<Contact> mine;

  /// Contacts of other profiles that this one does not have, with that profile's name.
  final List<({Contact contact, String from})> others;

  /// Newest first, with the name of who it was.
  final List<({AshaEntry entry, String? who})> log;

  bool get hasAsha => mine.any((c) => c.role == ContactRole.asha);

  @override
  List<Object?> get props => [mine, others, log];
}

ContactsState _read(AppSession session) {
  final data = session.data;
  final id = session.profile.id;
  final mine = [
    for (final c in data.contacts)
      if (c.profileId == id) c,
  ];
  return ContactsState(
    mine: mine,
    others: [
      for (final c in data.contacts)
        if (c.profileId != id && !mine.any((m) => m.name == c.name && m.phone == c.phone))
          (contact: c, from: data.profiles.where((p) => p.id == c.profileId).firstOrNull?.name ?? ''),
    ],
    log: [
      for (final e in newestFirst(data.ashaLog.where((a) => a.profileId == id), (a) => a.date))
        (entry: e, who: mine.where((c) => c.id == e.contactId).firstOrNull?.name),
    ],
  );
}

class ContactsViewModel extends SessionViewModel<ContactsState> {
  ContactsViewModel(SessionCubit session) : super(session, _read);
}
