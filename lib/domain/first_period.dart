/// A rough outlook for a first period: a window of months, never a date.
/// Sources:
///  - Lacroix AE et al., "Physiology, Menarche", StatPearls, NCBI Bookshelf NBK470216.
///    Not opened while writing this (the site showed a browser check).
///  - American Academy of Pediatrics, healthychildren.org, "Physical Development in Girls:
///    What to Expect During Puberty" (read 22 Dec 2026): discharge starts about 6 to 12
///    months before the first period; the first period comes within 2 to 3 years of breast buds.
///  - University of Chicago Medicine, "Getting your period: what is a normal menstrual cycle
///    for teens and preteens?" (read 22 Dec 2026): most start between 10 and 15; see a doctor
///    for no period by 15 or breast development before about 8.
/// The "3 years after breast development with no period" rule was not confirmed in the two
/// pages read; check it against NBK470216.
/// A gynaecologist or paediatrician should review this before public release.
///
/// Port of src/lib/firstPeriod.ts.
library;

import 'dart:math';

import 'package:equatable/equatable.dart';

import 'age.dart';
import 'models.dart';

enum Basis { discharge, breast, age, unknown }

enum OutlookReason { discharge, breast, agree, differ, hair, spurt, motherAge }

enum OutlookDoctor { earlyBreast, by15, threeYears }

enum OutlookConfidence { fair, low, none }

class Outlook extends Equatable {
  const Outlook({
    required this.basis,
    this.from,
    this.to,
    required this.anyTime,
    required this.confidence,
    required this.reasons,
    required this.doctor,
  });

  final Basis basis;

  /// 'YYYY-MM'. Absent when there is no personal estimate.
  final String? from;
  final String? to;

  /// The signs point to a time that has passed: it could start at any time.
  final bool anyTime;
  final OutlookConfidence confidence;
  final List<OutlookReason> reasons;
  final List<OutlookDoctor> doctor;

  @override
  List<Object?> get props => [basis, from, to, anyTime, confidence, reasons, doctor];
}

Outlook outlook(Profile profile, ISODate today) {
  final s = profile.puberty ?? const Puberty();
  final now = monthIndex(today);
  final discharge = s.discharge == null ? null : monthIndex(s.discharge!);
  final breast = s.breast == null ? null : monthIndex(s.breast!);
  final age = ageMonths(profile, today);

  final reasons = <OutlookReason>[];
  var basis = age == null ? Basis.unknown : Basis.age;
  var confidence = OutlookConfidence.none;
  (int, int)? range;
  if (discharge != null) {
    basis = Basis.discharge;
    confidence = OutlookConfidence.fair;
    range = (discharge + 6, discharge + 12);
    reasons.add(OutlookReason.discharge);
    if (breast != null) {
      final agrees = breast + 24 <= range.$2 && breast + 36 >= range.$1;
      reasons.add(agrees ? OutlookReason.agree : OutlookReason.differ);
      if (!agrees) confidence = OutlookConfidence.low;
    }
  } else if (breast != null) {
    basis = Basis.breast;
    confidence = OutlookConfidence.low;
    range = (breast + 24, breast + 36);
    reasons.add(OutlookReason.breast);
  }
  if (s.hair ?? false) reasons.add(OutlookReason.hair);
  if (s.spurt ?? false) reasons.add(OutlookReason.spurt);
  if (s.motherAge != null) reasons.add(OutlookReason.motherAge);

  final doctor = <OutlookDoctor>[
    // An unknown birth month counts as January here, so the flag is only raised when certain.
    if (breast != null && profile.birthYear != null && breast - (profile.birthYear! * 12 + (profile.birthMonth ?? 1) - 1) < 8 * 12)
      OutlookDoctor.earlyBreast,
    if (age != null && age >= 15 * 12) OutlookDoctor.by15,
    if (breast != null && now - breast >= 36) OutlookDoctor.threeYears,
  ];

  final anyTime = range != null && range.$2 < now;
  final dated = range != null && !anyTime;
  return Outlook(
    basis: basis,
    from: dated ? indexMonth(max(range.$1, now)) : null,
    to: dated ? indexMonth(range.$2) : null,
    anyTime: anyTime,
    confidence: confidence,
    reasons: reasons,
    doctor: doctor,
  );
}

/// Whether to carry a kit between two days. Without an estimate, from age 10 it cannot be ruled out.
bool couldStart(Profile profile, ISODate start, ISODate end, ISODate today) {
  final o = outlook(profile, today);
  if (o.anyTime) return true;
  if (o.from != null && o.to != null) return monthIndex(start) <= monthIndex(o.to!) && monthIndex(end) >= monthIndex(o.from!);
  final age = ageMonths(profile, end);
  return age == null || age >= 10 * 12;
}
