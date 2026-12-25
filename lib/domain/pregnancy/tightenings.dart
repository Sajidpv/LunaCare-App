/// Tightening times and the alerts drawn from them. An alert only ever raises concern.
/// Port of src/lib/pregnancy/tightenings.ts.
library;

import 'dart:math';

import '../models.dart';
import 'weeks.dart';

const maxRows = 200;

/// `ALERTS` in the web app, in order of priority. All but [preterm] are stored, as [RunAlert].
enum Alert {
  preterm,
  long,
  six,
  five;

  static Alert? of(RunAlert? stored) => stored == null ? null : values.byName(stored.name);

  /// Null for [preterm], which comes from the dates and is never stored.
  RunAlert? get stored => this == preterm ? null : RunAlert.values.byName(name);
}

bool isPreterm(int? ageDays) => ageDays == null || ageDays < termDays;

/// What the times themselves show, first match. [now] in milliseconds.
Alert? rowsAlert(List<TighteningRow> rows, int now) {
  final n = rows.length;
  // Only the open last row is still running; an older one without an end says nothing about length.
  for (var i = 0; i < n; i++) {
    final r = rows[i];
    if ((r.e ?? (i == n - 1 ? now : r.s)) - r.s > 120000) return Alert.long;
  }
  for (var i = 5; i < n; i++) {
    if (rows[i].s - rows[i - 5].s <= 600000) return Alert.six;
  }
  if (n >= 3 && rows[n - 1].s - rows[n - 2].s <= 300000 && rows[n - 2].s - rows[n - 3].s <= 300000) return Alert.five;
  return null;
}

/// The higher of two, so that one once shown is never replaced by a milder one.
Alert? higherAlert(Alert? a, Alert? b) {
  if (a == null || b == null) return a ?? b;
  return a.index <= b.index ? a : b;
}

Alert? contractionAlert(List<TighteningRow> rows, int now, int? ageDays, [Alert? seen]) =>
    isPreterm(ageDays) ? Alert.preterm : higherAlert(seen, rowsAlert(rows, now));

List<TighteningRow> startRow(List<TighteningRow> rows, int now) =>
    rows.length >= maxRows ? rows : [...rows, TighteningRow(s: max(now, rows.lastOrNull?.s ?? 0))];

List<TighteningRow> stopRow(List<TighteningRow> rows, int now) => [
  for (final (i, r) in rows.indexed)
    if (i == rows.length - 1 && r.e == null) TighteningRow(s: r.s, e: max(now, r.s)) else r,
];

/// Takes back the last tap.
List<TighteningRow> undoTap(List<TighteningRow> rows) {
  final last = rows.lastOrNull;
  if (last == null) return rows;
  final before = rows.sublist(0, rows.length - 1);
  return last.e == null ? before : [...before, TighteningRow(s: last.s)];
}

bool running(List<TighteningRow> rows) => rows.isNotEmpty && rows.last.e == null;

/// Whole seconds as m:ss.
String span(int ms) {
  final s = (ms / 1000 + 0.5).floor();
  return '${(s / 60).floor()}:${'${s.remainder(60)}'.padLeft(2, '0')}';
}
