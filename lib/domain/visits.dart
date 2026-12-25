/// Doctor visits, contacts and their linked appointments. Records only.
/// Port of src/lib/visits.ts.
library;

import '../core/dates.dart';
import '../core/sort.dart';
import 'models.dart';
import 'ops.dart';

final _notDigit = RegExp(r'\D');
final _phone = RegExp(r'^[+0-9 ()-]{3,20}$');
final _digit = RegExp(r'\d');

/// `tel:` with everything but digits and a leading plus removed, so nothing else can be dialled.
String telHref(String phone) {
  final digits = phone.replaceAll(_notDigit, '');
  return 'tel:${phone.trim().startsWith('+') ? '+' : ''}$digits';
}

bool isPhone(String phone) => _phone.hasMatch(phone) && _digit.hasMatch(phone);

List<T> newestFirst<T>(Iterable<T> rows, ISODate Function(T row) date) => stableSorted(rows, (a, b) => date(b).compareTo(date(a)));

List<VisitTest> openTests(Visit visit) => [for (final t in visit.tests) if (!t.done) t];

List<Visit> searchVisits(List<Visit> visits, String text, bool openOnly) {
  final q = text.trim().toLowerCase();
  return [
    for (final v in newestFirst(visits, (v) => v.date))
      if ((!openOnly || openTests(v).isNotEmpty) &&
          (q.isEmpty ||
              [v.doctor, v.place, v.reason, v.said, for (final t in v.tests) ...[t.name, t.note]]
                  .any((x) => x?.toLowerCase().contains(q) ?? false)))
        v,
  ];
}

/// The one appointment linked to a record: made, moved or removed with its next date.
/// Returns the id to keep on the record.
({String? planId, List<Op> ops}) linkedPlan(
  List<Plan> plans,
  String? planId,
  ({ISODate date, String title, String profileId})? next,
  String Function() newId,
) {
  final old = plans.where((p) => p.id == planId).firstOrNull;
  if (next == null) return (planId: null, ops: [if (old != null) Remove(Kind.plans, old.id)]);
  final value =
      old?.copyWith(start: next.date, end: next.date) ??
      Plan(id: newId(), profileId: next.profileId, title: next.title, kind: PlanKind.appointment, start: next.date, end: next.date);
  return (planId: value.id, ops: [Put(value)]);
}

/// The next visit date of a profile: the earliest linked appointment from today on.
Plan? nextVisit(AppData data, String profileId, ISODate today) {
  final ids = {for (final v in data.visits) if (v.profileId == profileId) v.planId};
  return stableSorted(
    data.plans.where((p) => ids.contains(p.id) && p.start.compareTo(today) >= 0),
    (a, b) => a.start.compareTo(b.start),
  ).firstOrNull;
}

/// Today's neutral notice: a visit within 3 days, or tests still open the day before one.
({ISODate date, bool tests})? visitNotice(AppData data, String profileId, ISODate today) {
  final next = nextVisit(data, profileId, today);
  if (next == null) return null;
  final days = diffDays(next.start, today);
  final tests = next.start == addDays(today, 1) && data.visits.any((v) => v.profileId == profileId && openTests(v).isNotEmpty);
  return days <= 3 ? (date: next.start, tests: tests) : null;
}

List<AskItem> asksFor(AppData data, String profileId, AskList list) => stableSorted(
  data.asks.where((a) => a.profileId == profileId && a.list == list),
  (a, b) => a.order - b.order,
);
