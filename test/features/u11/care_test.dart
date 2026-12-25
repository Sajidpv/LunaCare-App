/// Package U11: visits, contacts, sharing.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/i18n.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/calendar/share_dates.dart';
import 'package:lunacare/platform/device.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:lunacare/ui/sheet.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

const tall = Size(360, 3000);

class FakeDevice implements Device {
  final saved = <({String name, String text})>[];
  final links = <Uri>[];
  final shared = <String>[];
  final copied = <String>[];
  bool canShare = true;

  @override
  InstallPlace get place => InstallPlace.other;
  @override
  bool get canPromptInstall => false;
  @override
  Future<void> promptInstall() async {}
  @override
  Future<bool> saveFile(String name, String text, String mimeType) async {
    saved.add((name: name, text: text));
    return true;
  }

  @override
  Future<String?> pickTextFile({required int maxBytes}) async => null;
  @override
  Future<bool> shareText(String text) async {
    if (canShare) shared.add(text);
    return canShare;
  }

  @override
  Future<void> copy(String text) async => copied.add(text);
  @override
  Future<bool> openLink(Uri link) async {
    links.add(link);
    return true;
  }

  @override
  Future<void> printHtml(String html) async {}
}

FakeDevice useDevice() {
  final real = Device.instance;
  final device = FakeDevice();
  Device.instance = device;
  addTearDown(() => Device.instance = real);
  return device;
}

AppData care() => sample().copyWith(
  plans: const [Plan(id: 'pv', profileId: 'p1', title: 'Appointment', start: '2026-12-30', end: '2026-12-30', kind: PlanKind.appointment)],
  contacts: const [
    Contact(id: 'c1', profileId: 'p1', role: ContactRole.asha, name: 'Suja', phone: '+91 98470 00000', place: 'Ward 4'),
    Contact(id: 'c2', profileId: 'p1', role: ContactRole.doctor, name: 'Dr Seedname'),
  ],
  visits: const [
    Visit(
      id: 'v1',
      profileId: 'p1',
      date: '2026-12-01',
      doctor: 'Dr Seedname',
      said: 'Seedsaid rest',
      tests: [VisitTest(name: 'Seedscan', done: false)],
      planId: 'pv',
    ),
    Visit(id: 'v2', profileId: 'p1', date: '2026-11-02', place: 'Taluk hospital', reason: 'Fever'),
  ],
  asks: const [
    AskItem(id: 'q1', profileId: 'p1', list: AskList.asha, text: 'Seedaddress change', done: false, order: 1),
    AskItem(id: 'q2', profileId: 'p1', list: AskList.doctor, text: 'Seed question', done: false, order: 1),
  ],
);

Finder field(String label) => find.descendant(of: find.byWidgetPredicate((w) => w is LcField && w.label == label), matching: find.byType(EditableText));
Finder typed(String label) => find.descendant(of: find.byWidgetPredicate((w) => w is FieldFrame && w.label == label), matching: find.byType(EditableText));
Finder button(String label) => find.byWidgetPredicate((w) => w is LcButton && (w.label == label || w.text == label));
Finder toggle(String label) => find.byWidgetPredicate((w) => w is LcSwitch && w.label == label);
Finder inSheet(Finder f) => find.descendant(of: find.byType(LcSheet), matching: f);

/// A date as if picked in the calendar.
Future<void> pick(Harness h, String label, String date) async {
  h.tester.widget<DateField>(find.byWidgetPredicate((w) => w is DateField && w.label == label)).onChanged(date);
  await h.settle();
}

void main() {
  testWidgets('visits: listed, searched, only those with tests to do', (tester) async {
    final h = await openApp(tester, location: '/visits', data: care(), size: tall);
    expect(find.text('1 December 2026'), findsOneWidget);
    expect(find.text('Tests to do: 1'), findsOneWidget);
    expect(find.text('Next visit: 30 December'), findsOneWidget);
    expect(find.text('Taluk hospital, Fever'), findsOneWidget);
    await tester.enterText(field('Search'), 'seedscan');
    await h.settle();
    expect(find.text('2 November 2026'), findsNothing);
    await tester.enterText(field('Search'), 'nothing like it');
    await h.settle();
    expect(find.text('1 December 2026'), findsNothing);
    await tester.enterText(field('Search'), '');
    await h.tap(toggle('Tests still to do'));
    expect(find.text('1 December 2026'), findsOneWidget);
    expect(find.text('2 November 2026'), findsNothing);
  });

  testWidgets('visits: a next date makes one appointment, and Undo takes both back', (tester) async {
    final h = await openApp(tester, location: '/visits', data: care(), size: tall);
    await h.tap(button('Add a visit'));
    await tester.enterText(field('Reason'), 'Reload reason');
    await tester.enterText(typed('Doctor'), 'Dr New');
    await h.tap(button('Add to what was said: Seed question'));
    await h.tap(button('Add a test'));
    await h.tap(button('Add a test'));
    await tester.enterText(field('Test 1'), ' Blood ');
    await pick(h, 'Next visit date', '2027-01-05');
    await h.tap(button('Save'));
    final visit = h.data.visits.singleWhere((v) => v.reason == 'Reload reason');
    expect([visit.date, visit.doctor, visit.said, visit.place], ['2026-12-22', 'Dr New', 'Seed question', null]);
    expect(visit.tests.map((t) => t.name), ['Blood']);
    final plan = h.data.plans.singleWhere((p) => p.start == '2027-01-05');
    expect([plan.id, plan.title, plan.kind], [visit.planId, 'Appointment', PlanKind.appointment]);
    expect(h.data.asks.firstWhere((a) => a.id == 'q2').done, isTrue);
    await h.tap(find.text('Undo'));
    expect(h.data.visits, hasLength(2));
    expect(h.data.plans, hasLength(1));
    expect(h.data.asks.firstWhere((a) => a.id == 'q2').done, isFalse);
  });

  testWidgets('visits: ?add=1 opens a new visit; her doctors are offered', (tester) async {
    final h = await openApp(tester, location: '/visits?add=1', data: care(), size: tall);
    expect(inSheet(find.text('For Anju')), findsOneWidget);
    await h.tap(typed('Doctor'));
    await h.tap(find.text('Dr Seedname').last);
    await h.tap(button('Save'));
    expect(h.data.visits.last.doctor, 'Dr Seedname');
  });

  testWidgets('visits: the appointment goes to the calendar file; delete asks, and can keep it', (tester) async {
    final device = useDevice();
    final h = await openApp(tester, location: '/visits', data: care(), size: tall);
    await h.tap(find.text('1 December 2026'));
    await h.tap(button('Add to phone calendar'));
    expect(device.saved.single.name, 'lunacare-reminders.ics');
    expect(device.saved.single.text, contains('SUMMARY:LunaCare reminder'));
    expect(device.saved.single.text, isNot(contains('Seedname')));
    LockHold.release();
    await h.tap(inSheet(button('Delete')));
    expect(find.text('Delete this visit?'), findsOneWidget);
    await h.tap(toggle('Also remove its appointment'));
    await h.tap(button('Delete').last);
    expect(find.byType(LcSheet), findsNothing);
    expect(h.data.visits.map((v) => v.id), ['v2']);
    expect(h.data.plans, hasLength(1));
  });

  testWidgets('questions: added, ticked and deleted', (tester) async {
    final h = await openApp(tester, location: '/visits', data: care(), size: tall);
    await tester.enterText(field('New question'), '  Iron?  ');
    await h.settle();
    await h.tap(button('Add'));
    final added = h.data.asks.last;
    expect([added.text, added.order, added.list], ['Iron?', 2, AskList.doctor]);
    expect(tester.widget<EditableText>(field('New question')).controller.text, '');
    await h.tap(toggle('Iron?'));
    expect(h.data.asks.last.done, isTrue);
    await h.tap(button('Delete: Iron?'));
    expect(h.data.asks, hasLength(2));
  });

  testWidgets('contacts: nothing is sent or logged without a tap; the message has no health data', (tester) async {
    final device = useDevice();
    final h = await openApp(tester, location: '/contacts', data: care(), size: tall);
    await h.tap(button('108'));
    await h.tap(button('Call Suja'));
    expect(device.links.map((u) => '$u'), ['tel:108', 'tel:+919847000000']);
    await h.tap(button('Prepare a message').first);
    expect(tester.widget<LcSwitch>(inSheet(toggle('Seedaddress change'))).value, isFalse);
    await h.tap(button('Next'));
    expect(
      tester.widget<EditableText>(field('This exact text will be sent. You can change it.')).controller.text,
      'Hello Suja, this is Anju. Could you please call or visit when you are free?',
    );
    await h.tap(button('Close'));
    expect(find.byType(LcSheet), findsNothing);
    expect(h.data.ashaLog, isEmpty);
    expect(device.shared, isEmpty);
  });

  testWidgets('contacts: after copying she is asked, and may log it', (tester) async {
    final device = useDevice();
    final h = await openApp(tester, location: '/contacts', data: care(), size: tall);
    await h.tap(button('Prepare a message').first);
    await h.tap(inSheet(toggle('Seedaddress change')));
    await h.tap(button('Next'));
    await tester.enterText(field('This exact text will be sent. You can change it.'), 'Hi & bye');
    await h.tap(button('WhatsApp'));
    expect('${device.links.single}', 'whatsapp://send?text=Hi%20%26%20bye');
    await h.tap(button('Copy'));
    expect(device.copied, ['Hi & bye']);
    expect(find.text('Copied.'), findsOneWidget);
    device.canShare = false;
    await h.tap(button('Share'));
    expect(button('Share'), findsNothing);
    await h.tap(button('Close'));
    expect(find.text('Did you send it?'), findsOneWidget);
    expect(h.data.ashaLog, isEmpty);
    await h.tap(inSheet(button('Add to log')));
    final entry = h.data.ashaLog.single;
    expect([entry.date, entry.contactId, entry.type, entry.told], ['2026-12-22', 'c1', AshaType.told, 'Seedaddress change']);
    LockHold.release();
  });

  testWidgets('log: an entry with a next date, moved items go; deleting removes its appointment', (tester) async {
    final h = await openApp(tester, location: '/contacts', data: care(), size: tall);
    await h.tap(button('Add to log'));
    await h.tap(button('Move into this entry: Seedaddress change'));
    await h.tap(inSheet(toggle('Health centre informed')));
    await pick(h, 'Next date', '2027-02-01');
    await h.tap(button('Save'));
    final entry = h.data.ashaLog.single;
    expect([entry.contactId, entry.told, entry.informed], ['c1', 'Seedaddress change', true]);
    expect(h.data.plans, hasLength(2));
    expect(h.data.asks.map((a) => a.id), ['q2']);
    expect(find.text('Suja, Seedaddress change, Health centre informed'), findsOneWidget);
    await h.tap(find.text('22 December, I told them'));
    await h.tap(button('Delete'));
    expect(h.data.ashaLog, isEmpty);
    expect(h.data.plans, hasLength(1));
  });

  testWidgets('contacts: added with a checked number, edited, deleted; copied from another profile', (tester) async {
    final data = care();
    const other = Profile(id: 'p2', name: 'Amma', createdAt: '2026-01-02T00:00:00.000Z', stage: Stage.cycling, showFertile: true);
    final h = await openApp(
      tester,
      location: '/contacts',
      data: data.copyWith(
        profiles: [...data.profiles, other],
        contacts: [...data.contacts, const Contact(id: 'o1', profileId: 'p2', role: ContactRole.jphn, name: 'Leela', phone: '0484 222')],
      ),
      size: tall,
    );
    await h.tap(button('Copy Leela (Amma)'));
    await h.tap(inSheet(button('Add')));
    expect(h.data.contacts.where((c) => c.profileId == 'p1' && c.name == 'Leela'), hasLength(1));
    expect(button('Copy Leela (Amma)'), findsNothing);
    await h.tap(button('Add a contact'));
    await tester.enterText(field('Name'), 'PHC');
    await tester.enterText(field('Phone'), 'abc');
    await h.settle();
    expect(inSheet(find.textContaining('Use digits')), findsOneWidget);
    expect(tester.widget<LcButton>(button('Save')).onTap, isNull);
    await tester.enterText(field('Phone'), '0484 111');
    await h.settle();
    await h.tap(find.widgetWithText(LcChip, 'Hospital'));
    await h.tap(button('Save'));
    final saved = h.data.contacts.singleWhere((c) => c.name == 'PHC');
    expect([saved.role, saved.phone, saved.note], [ContactRole.hospital, '0484 111', null]);
    await h.tap(find.text('PHC'));
    await h.tap(inSheet(button('Delete')));
    expect(h.data.contacts.where((c) => c.name == 'PHC'), isEmpty);
  });

  testWidgets('the expected dates are shared only as she sees them', (tester) async {
    final device = useDevice();
    final h = await openApp(tester, location: '/calendar', data: sample(), size: tall);
    expect(find.byType(ShareDates), findsOneWidget);
    await h.tap(button('Share expected dates'));
    await h.tap(button('Share').last);
    expect(device.shared.single, startsWith('Next period around '));
    expect(device.shared.single.split('\n'), hasLength(2));
    LockHold.release();
  });

  testWidgets('discreet titles; Malayalam at 200% on 320 px has no overflow', (tester) async {
    const prefs = Prefs(onboarded: true, checkInAuto: false, lang: Lang.ml, discreet: true);
    for (final path in ['/visits', '/contacts', '/visits?add=1']) {
      await openApp(tester, location: path, data: care(), prefs: prefs, size: const Size(320, 4000), textScale: 2);
      expect(tester.takeException(), isNull, reason: path);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('every sheet fits in Malayalam at 200% on 320 px', (tester) async {
    final h = await openApp(
      tester,
      location: '/contacts',
      data: care(),
      prefs: const Prefs(onboarded: true, checkInAuto: false, lang: Lang.ml),
      size: const Size(320, 5000),
      textScale: 2,
    );
    Future<void> close() async {
      Navigator.of(tester.element(find.byType(LcSheet))).pop();
      await h.settle();
    }

    String word(String key) => Strings.of(Lang.ml).t(key, {'name': 'Suja'});
    for (final open in [
      find.text('Suja'),
      button(word('care.prepare')).first,
      button(word('care.addLog')),
      button(word('care.addContact')),
      button(word('care.helpTitle')).first,
    ]) {
      await h.tap(open);
      expect(find.byType(LcSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close();
    }
  });
}
