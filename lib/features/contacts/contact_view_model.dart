/// The rules of `ContactSheet` of src/app/contacts/page.tsx.
library;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/ids.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../domain/visits.dart';

class ContactForm extends Equatable {
  const ContactForm({required this.role, required this.name, required this.phone, required this.place, required this.note});
  final ContactRole role;
  final String name;
  final String phone;
  final String place;
  final String note;

  bool get badPhone => phone.trim().isNotEmpty && !isPhone(phone.trim());
  bool get valid => name.trim().isNotEmpty && !badPhone;

  ContactForm copyWith({ContactRole? role, String? name, String? phone, String? place, String? note}) =>
      ContactForm(role: role ?? this.role, name: name ?? this.name, phone: phone ?? this.phone, place: place ?? this.place, note: note ?? this.note);

  @override
  List<Object?> get props => [role, name, phone, place, note];
}

class ContactViewModel extends Cubit<ContactForm> {
  ContactViewModel({this.contact})
    : super(
        ContactForm(
          role: contact?.role ?? ContactRole.asha,
          name: contact?.name ?? '',
          phone: contact?.phone ?? '',
          place: contact?.place ?? '',
          note: contact?.note ?? '',
        ),
      );

  final Contact? contact;

  void set(ContactForm Function(ContactForm f) edit) => emit(edit(state));

  List<Op> save(String profileId) {
    final f = state;
    String? text(String s) => s.trim().isEmpty ? null : s.trim();
    return [
      Put(
        Contact(
          id: contact?.id ?? newId(),
          profileId: profileId,
          role: f.role,
          name: f.name.trim(),
          phone: text(f.phone),
          place: text(f.place),
          note: text(f.note),
        ),
      ),
    ];
  }

  List<Op> remove() => [Remove(Kind.contacts, contact!.id)];
}
