/// iCalendar (RFC 5545) export. Port of src/lib/ics.ts: the text is the same byte for byte.
library;

import 'dart:math';

import 'package:equatable/equatable.dart';

import '../core/dates.dart';
import 'medicines.dart';
import 'models.dart';

class IcsEvent extends Equatable {
  const IcsEvent({
    required this.uid,
    required this.title,
    required this.start,
    this.end,
    this.time,
    this.daily = false,
    this.rrule,
    this.alarmDaysBefore,
    this.note,
  });

  final String uid;
  final String title;
  final ISODate start;

  /// Last day, inclusive. All-day events only.
  final ISODate? end;

  /// 'HH:MM' floating local time; omit for an all-day event.
  final String? time;
  final bool daily;

  /// A repeat rule; takes the place of [daily].
  final String? rrule;
  final int? alarmDaysBefore;
  final String? note;

  @override
  List<Object?> get props => [uid, title, start, end, time, daily, rrule, alarmDaysBefore, note];
}

final _lineBreak = RegExp(r'\r\n|\r|\n');
// An id comes from a backup file too: a line break in one must not start a new line.
final _anyControl = RegExp(r'[\u0000-\u001f\u007f]');
final _controls = RegExp(r'[\u0000-\u0008\u000b-\u001f\u007f]');

String escapeText(String text) => text
    .replaceAll(r'\', r'\\')
    .replaceAll(';', r'\;')
    .replaceAll(',', r'\,')
    .replaceAll(_lineBreak, r'\n')
    .replaceAll(_controls, '');

int _utf8Length(int rune) => rune < 0x80
    ? 1
    : rune < 0x800
    ? 2
    : rune < 0x10000
    ? 3
    : 4;

/// Folds at 75 octets without splitting a UTF-8 character.
String foldLine(String line) {
  final parts = <String>[];
  var part = StringBuffer();
  var size = 0;
  for (final rune in line.runes) {
    final bytes = _utf8Length(rune);
    final limit = parts.isNotEmpty ? 74 : 75; // continuation lines start with a space
    if (size + bytes > limit) {
      parts.add(part.toString());
      part = StringBuffer();
      size = 0;
    }
    part.writeCharCode(rune);
    size += bytes;
  }
  parts.add(part.toString());
  return parts.join('\r\n ');
}

String _compactDate(ISODate iso) => iso.replaceAll('-', '');

/// `toISOString()` without its punctuation and milliseconds.
String _stamp(DateTime now) {
  final d = now.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}${two(d.month)}${two(d.day)}T${two(d.hour)}${two(d.minute)}${two(d.second)}Z';
}

/// Rises with every export without storing a counter.
int _sequence(DateTime now) => max(0, ((now.millisecondsSinceEpoch - DateTime.utc(2025).millisecondsSinceEpoch) / 1000).floor());

String buildIcs(List<IcsEvent> events, DateTime now) {
  // The UIDs below keep the old "@thinkal" suffix, so a re-export updates events already in her calendar.
  final lines = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//LunaCare//LunaCare//EN', 'CALSCALE:GREGORIAN'];
  for (final e in events) {
    lines.addAll(['BEGIN:VEVENT', 'UID:${e.uid.replaceAll(_anyControl, '')}', 'DTSTAMP:${_stamp(now)}', 'SEQUENCE:${_sequence(now)}']);
    final time = e.time;
    if (time != null) {
      lines.addAll(['DTSTART:${_compactDate(e.start)}T${time.replaceFirst(':', '')}00', 'DURATION:PT15M']);
    } else {
      lines.addAll([
        'DTSTART;VALUE=DATE:${_compactDate(e.start)}',
        'DTEND;VALUE=DATE:${_compactDate(addDays(e.end ?? e.start, 1))}', // exclusive
      ]);
    }
    if (e.rrule != null) {
      lines.add('RRULE:${e.rrule}');
    } else if (e.daily) {
      lines.add('RRULE:FREQ=DAILY');
    }
    lines.add('SUMMARY:${escapeText(e.title)}');
    final note = e.note;
    if (note != null && note.isNotEmpty) lines.add('DESCRIPTION:${escapeText(note)}');
    final before = e.alarmDaysBefore ?? 0;
    final trigger = before != 0
        ? '-P${before}D'
        : time != null
        ? 'PT0S'
        : null;
    if (trigger != null) {
      lines.addAll(['BEGIN:VALARM', 'ACTION:DISPLAY', 'DESCRIPTION:${escapeText(e.title)}', 'TRIGGER:$trigger', 'END:VALARM']);
    }
    lines.add('END:VEVENT');
  }
  lines.add('END:VCALENDAR');
  return '${lines.map(foldLine).join('\r\n')}\r\n';
}

IcsEvent expectedPeriodEvent(String profileId, ({ISODate from, ISODate to}) window, String title, [String? note]) => IcsEvent(
  note: note,
  uid: 'expected-$profileId@thinkal',
  title: title,
  start: window.from,
  end: window.to,
  alarmDaysBefore: 2,
);

const _byDay = ['SU', 'MO', 'TU', 'WE', 'TH', 'FR', 'SA'];

/// Repeating reminders for a medicine's schedule. "As needed" and ended ones have none.
List<IcsEvent> medicineEvents(KitItem item, ISODate today, String title) {
  if (item.when == Schedule.asNeeded) return const [];
  final start = nextDue(item, today);
  if (start == null) return const [];
  if (item.when == Schedule.pack && item.pack?.type == PackType.p21) {
    // One event for each of six packs; the first has only the days left in it.
    final first = addDays(today, 1 - packDay(item, today));
    final number = (diffDays(first, item.start!) / 28).floor();
    final from = first.compareTo(item.start!) < 0 ? item.start! : first;
    final events = <IcsEvent>[];
    for (var k = 0; k < 6; k++) {
      final pack = addDays(from, k * 28);
      final begin = k == 0 && today.compareTo(pack) > 0 ? today : pack;
      final count = 21 - diffDays(begin, pack);
      if (count < 1) continue;
      for (final time in item.times) {
        events.add(
          IcsEvent(
            uid: 'med-${item.id}-${time.replaceFirst(':', '')}-${max(0, number) + k + 1}@thinkal',
            title: title,
            start: begin,
            time: time,
            rrule: 'FREQ=DAILY;COUNT=$count',
          ),
        );
      }
    }
    return events;
  }
  final rule = item.when == Schedule.weekdays
      ? 'FREQ=WEEKLY;BYDAY=${(item.days ?? const []).map((d) => _byDay[d]).join(',')}'
      : item.when == Schedule.interval && (item.every ?? 0) != 0
      ? 'FREQ=DAILY;INTERVAL=${item.every}'
      : 'FREQ=DAILY';
  final until = item.end != null ? ';UNTIL=${_compactDate(item.end!)}T235959' : '';
  return [
    for (final time in item.times)
      IcsEvent(
        uid: 'med-${item.id}-${time.replaceFirst(':', '')}@thinkal',
        title: title,
        start: start,
        time: time,
        daily: true,
        rrule: rule + until,
      ),
  ];
}

IcsEvent planEvent(Plan plan, String title) => IcsEvent(uid: 'plan-${plan.id}@thinkal', title: title, start: plan.start, end: plan.end);

/// A daily-list item at a time she chooses.
IcsEvent listItemEvent(String itemId, String time, ISODate today, String title) =>
    IcsEvent(uid: 'item-$itemId@thinkal', title: title, start: today, time: time, daily: true);
