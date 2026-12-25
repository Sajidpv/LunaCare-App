library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/routes.dart';
import 'package:lunacare/app/session.dart';
import 'package:lunacare/data/store.dart';
import 'package:lunacare/domain/models.dart';

import '../helpers/sample.dart';

SessionState state(StoreStatus status, {bool onboarded = true, AppData? data}) => SessionState(
  StoreState(
    status: status,
    prefs: Prefs(onboarded: onboarded),
    data: data ?? sample(),
  ),
  '2026-12-22',
);

void main() {
  final ready = state(StoreStatus.ready);
  final fresh = state(StoreStatus.ready, onboarded: false, data: const AppData());

  test('welcome first, and only once', () {
    expect(guard(fresh, Uri.parse('/calendar')), Routes.welcome);
    expect(guard(fresh, Uri.parse('/welcome')), isNull);
    expect(guard(ready, Uri.parse('/welcome')), Routes.today);
    expect(guard(ready, Uri.parse('/settings#privacy')), isNull);
    // Onboarded, but every profile was deleted.
    expect(guard(state(StoreStatus.ready, data: const AppData()), Uri.parse('/kit')), Routes.welcome);
  });

  test('no redirect while locked or loading: the gate covers the page and the address stays', () {
    for (final s in [StoreStatus.locked, StoreStatus.loading, StoreStatus.error]) {
      expect(guard(state(s), Uri.parse('/doctor')), isNull);
    }
  });

  test('unknown addresses are left for the 404 page', () {
    expect(guard(ready, Uri.parse('/nope')), isNull);
    expect(guard(fresh, Uri.parse('/nope')), isNull);
  });

  test('nothing leads outside the app', () {
    for (final bad in [
      'https://evil.example/',
      '//evil.example/x',
      'javascript:alert(1)',
      '/%2F%2Fevil.example',
      '/%5Cevil.example',
      '/x%00',
      '/${'a' * 300}',
      'calendar',
    ]) {
      final uri = Uri.parse(bad);
      expect(insideLocation(uri), isNull, reason: bad);
      expect(Routes.all, contains(guard(ready, uri)));
    }
    expect(insideLocation(Uri.parse('/visits?add=1')), '/visits?add=1');
  });

  test('pregnancy pages open in that stage only', () {
    AppSession session(Stage stage) => AppSession(
      data: sample(),
      prefs: const Prefs(),
      profile: profile.copyWith(stage: stage),
      today: '2026-12-22',
    );
    for (final path in Routes.all.where((r) => r.startsWith('/weeks'))) {
      expect(forbiddenReason(session(Stage.pregnant), path), isNull);
      expect(forbiddenReason(session(Stage.cycling), path), isNotNull);
      expect(forbiddenReason(session(Stage.firstPeriods), path), isNotNull);
    }
    expect(forbiddenReason(session(Stage.cycling), '/calendar'), isNull);
  });

  test('the server files know the same addresses', () {
    final wanted = {...Routes.all}..removeAll([Routes.today, Routes.forbidden]);
    final netlify = {
      for (final line in File('web/_redirects').readAsLinesSync())
        if (line.endsWith('/index.html 200') && !line.contains('/ /')) line.split(' ').first,
    };
    expect(netlify, wanted);
    final rule = RegExp(File('web/.htaccess').readAsLinesSync().firstWhere((l) => l.contains('RewriteRule ^(calendar')).trim().split(' ')[1]);
    for (final path in wanted) {
      expect(rule.hasMatch(path.substring(1)), isTrue, reason: path);
    }
    expect(rule.hasMatch('nope'), isFalse);
    expect(rule.hasMatch('weeks/nope'), isFalse);
  });
}
