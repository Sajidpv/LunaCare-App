"""Writes lib/domain/models.dart from the field list below (src/lib/types.ts of the web app).

Field syntax:  name[:jsonKey] type[?][ = default]
Types: str, date (ISODate), int, num, bool, enum names, class names, [T] lists, {K,V} maps.
Run: python3 tool/gen_models.py && dart format lib/domain/models.dart
"""
from pathlib import Path

ENUMS = '''
ProductId: pad cup tampon cloth underwear
Mucus: dry sticky thick wet stretchy
Stage: cycling firstPeriods pregnant
Relation: me daughter wife mother sister other
ReadyId: bag pad tell
MethodId: none withdrawal condom pillCombined pillPop pillUnsure chhaya injection implant ius copper patch ring sterilF sterilM fertilityAware lam other
MethodKind: antara cu380a cu375
EffectId: strings cameOut site smellyDischarge fever bleedAfterSex lowDrive weightUp
PregnancyBasis: lmp dueDate
Told: yes no skip
PlanLevel: beginner regular
SignId: acne hairGrowth hairThinning skinPatches
MealHabit: regular vegetables protein water
RoutineKind: water meal exercise rest sleep change care custom
MealId: breakfast lunch snack dinner
Flow: none spotting light medium heavy
SymptomId: cramps headache backPain bloating breastTenderness nausea acne tiredness diarrhoea constipation dischargeChange cravings legPain poorSleep dizziness pelvicPain jointPain muscleAches appetiteChange brainFog hotFlush nightSweats palpitations greasyHair drySkin hairThinning vaginalDryness itching painPeeing peeOften urineLeak painfulSex
MoodId: calm happy low irritable anxious tired
Intimacy: protected unprotected
SexBy: condom method
EcKind: pill iud
Leave: half full
ItemKind: medicine supply
Schedule: daily weekdays interval period asNeeded pack
Purpose: pregnancy pcos period other contraception
FoodTiming: before after
PlanKind: plan appointment
PlanSlot: v1 v2 v3 v4 scan sugar
RunAlert: long six five
ContactRole: asha jphn centre hospital doctor ambulance other
AshaType: told visited call centre
AskList: doctor asha
Lang: en ml
ThemePref: system light dark
'''
WIRED = {'PackType': {'p21': '21', 'p28': '28', 'continuous': 'continuous'}, 'TempUnit': {'c': 'C', 'f': 'F'}}

CLASSES = '''
CupInfo: startedOn date? | boiledOn date? | replaceOn date? | askAmount bool?
WashInfo: replaceOn date?
Products: using [ProductId] | adult bool? | remindH {ProductId,int}? | supply {ProductId,str}? | cup CupInfo? | washable {ProductId,WashInfo}?
Puberty: breast str? | discharge str? | hair bool? | spurt bool? | motherAge int? | ready [ReadyId]?
MethodUse: id str | method MethodId | start date | end date? | kind MethodKind? | shots [date]? | due date? | replaceBy date? | afterBirth bool? | birth date? | confirmed date? | checked date? | strings bool? | itemIds [str]?
Contra: uses [MethodUse] | show bool | adult bool? | trying bool? | onCalendar bool?
Peri: on bool | since date | confirmedGap date?
BodyNotes: mucus bool | basal bool
PregnancyInfo: basis PregnancyBasis | date date | startedOn date
PastPregnancy: from date | to date
BodySigns: enabled bool | adult bool? | told Told? | track [SignId] | showWeight bool | showWaist bool | hideFood bool | level PlanLevel
DailyPrefs: hidden bool | presetOffered bool
PregView: baby bool = true | sizes bool = true | food bool = true | week bool = true
Profile*: id str | name str | createdAt str | stage Stage | typicalCycle int? | typicalPeriod int? | alwaysUseTypical bool = false | hormonal bool = false | showFertile bool = false | showIntimacy bool = false | products Products? | peri Peri? | bodyNotes BodyNotes? | customSymptoms [str]? | birthDay int? | pregnancy PregnancyInfo? | pastPregnancies [PastPregnancy] = const [] | dismissed {str,str} = const {} | bodySigns BodySigns? | daily DailyPrefs? | relation Relation? | birthYear int? | birthMonth int? | puberty Puberty? | pregView PregView? | birthPlan [str]? | contra Contra?
CheckIn*: id str | profileId str | weekStart date | signs {SignId,int} = const {} | sleepy int? | meals [MealHabit] = const [] | otherMin int? | strengthDays int? | waistCm num?
RoutineItem*: id str | profileId str | kind RoutineKind | name str? | repeat bool | show RoutineShow | order int | supplyId str? | archived bool?
RoutineTick*: id str | profileId str | itemId str | date date | time str | minutes int? | meal MealId? | note str? | used bool? | product ProductId? | supplyId str? | out bool? | amountMl int?
Dose: itemId str | time str | at str? | used bool? | skipped bool?
Period*: id str | profileId str | start date | end date? | bleedThrough date? | excludeCycle bool?
SexNote: by [SexBy]? | broke bool?
DayLog*: id str | profileId str | date date | flow Flow? | soaking bool? | pain int? | symptoms [SymptomId] = const [] | moods [MoodId] = const [] | sleepH num? | tempC num? | weightKg num? | intimacy Intimacy? | sex SexNote? | ec EcKind? | effects [EffectId]? | leave Leave? | note str? | energy int? | custom [str]? | mucus Mucus? | basal bool? | doses [Dose] = const []
Pack: type PackType | inactive int?
KitItem*: id str | profileId str | kind ItemKind | name str | dose str? | times [str] = const [] | when Schedule? | pack Pack? | days [int]? | every int? | start date? | end date? | food FoodTiming? | purpose:for Purpose? | forText str? | prescriber str? | stock int? | lowAt int? | archived bool?
Purchase*: id str | profileId str | date date | label str | paise int
Plan*: id str | profileId str | title str | start date | end date | kind PlanKind | family bool? | slot PlanSlot? | done bool?
MovementNote*: id str | profileId str | date date | time str | minutes int | taps int | note str?
TighteningRow: s int | e int?
TighteningRun*: id str | profileId str | date date | rows [TighteningRow] = const [] | alert RunAlert?
Contact*: id str | profileId str | name str | phone str? | place str? | note str? | role ContactRole
VisitTest: name str | done bool | note str?
Visit*: id str | profileId str | date date | doctor str? | place str? | reason str? | said str? | tests [VisitTest] = const [] | planId str?
AshaEntry*: id str | profileId str | date date | contactId str? | type AshaType | told str? | advised str? | informed bool? | planId str?
AskItem*: id str | profileId str | list AskList | text str | done bool | order int
Prefs: lang Lang = Lang.en | theme ThemePref = ThemePref.system | discreet bool = false | weekStart int = 0 | tempUnit TempUnit = TempUnit.c | autoLockMin int = 1 | activeProfileId str? | lastBackupAt str? | checkInAuto bool? | onboarded bool = false
'''
KINDS = [('profiles', 'Profile'), ('periods', 'Period'), ('logs', 'DayLog'), ('items', 'KitItem'), ('purchases', 'Purchase'),
         ('plans', 'Plan'), ('checkins', 'CheckIn'), ('routines', 'RoutineItem'), ('ticks', 'RoutineTick'), ('movements', 'MovementNote'),
         ('tightenings', 'TighteningRun'), ('contacts', 'Contact'), ('visits', 'Visit'), ('ashaLog', 'AshaEntry'), ('asks', 'AskItem')]

enums = {l.split(':')[0]: l.split(':')[1].split() for l in ENUMS.strip().splitlines()}
all_enums = set(enums) | set(WIRED)
PRIM = {'str': 'String', 'date': 'ISODate', 'int': 'int', 'num': 'num', 'bool': 'bool'}

def dart(t):
    if t[0] == '[': return f'List<{dart(t[1:-1])}>'
    if t[0] == '{':
        k, v = t[1:-1].split(',')
        return f'Map<{dart(k)}, {dart(v)}>'
    return PRIM.get(t, t)

def read(t, e):
    if t in ('str', 'date'): return f'{e} as String'
    if t == 'bool': return f'{e} as bool'
    if t == 'int': return f'({e} as num).toInt()'
    if t == 'num': return f'_num({e})'
    if t in all_enums: return f'_enum({t}.values, {e})'
    if t[0] == '[': return f'_list({e}, (x) => {read(t[1:-1], "x")})'
    if t[0] == '{':
        k, v = t[1:-1].split(',')
        key = 'k' if k == 'str' else f'_enum({k}.values, k)'
        return f'_map({e}, (k) => {key}, (x) => {read(v, "x")})'
    return f'{t}.fromJson({"" if t == "RoutineShow" else "_obj("}{e}{"" if t == "RoutineShow" else ")"})'

def write(t, e):
    if t in PRIM: return e
    if t in all_enums: return f'wireOf({e})'
    if t[0] == '[':
        return e if t[1:-1] in PRIM else f'[for (final x in {e}) {write(t[1:-1], "x")}]'
    if t[0] == '{':
        k, v = t[1:-1].split(',')
        return f'{{for (final x in {e}.entries) {write(k, "x.key")}: {write(v, "x.value")}}}'
    return f'{e}.toJson()'

o = ['''// GENERATED by tool/gen_models.py. Do not edit: change the field list there and run it again.
// Field names and enum names are the stored ones; renaming any makes old data unreadable.
// ignore_for_file: lines_longer_than_80_chars, use_null_aware_elements
import 'package:equatable/equatable.dart';

/// A calendar day, 'YYYY-MM-DD', with no timezone.
typedef ISODate = String;

/// An enum whose stored text is not its Dart name.
abstract interface class Wired {
  String get wire;
}

String wireOf(Enum e) => e is Wired ? (e as Wired).wire : e.name;

T _enum<T extends Enum>(List<T> values, Object? v) => values.firstWhere((x) => wireOf(x) == v, orElse: () => throw FormatException('Unknown $T'));
Map<String, Object?> _obj(Object? v) => (v! as Map).cast<String, Object?>();
List<T> _list<T>(Object? v, T Function(Object? x) read) => List.unmodifiable((v! as List).map(read));
Map<K, V> _map<K, V>(Object? v, K Function(String k) key, V Function(Object? x) read) =>
    Map.unmodifiable({for (final e in (v! as Map).entries) if (e.value != null) key(e.key as String): read(e.value)});

/// Whole numbers come back whole, as in JavaScript.
num _num(Object? v) {
  final n = v! as num;
  return n is double && n == n.truncateToDouble() ? n.toInt() : n;
}

/// Everything that is stored. Absent fields are null and never written.
abstract class Model extends Equatable {
  const Model();
  Map<String, Object?> toJson();

  @override
  List<Object?> get props => [toJson()];

  @override
  bool get stringify => false;
}

/// A record with an id of its own: one row in the database.
abstract class Entry extends Model {
  const Entry();
  String get id;
}

/// `'daily' | 'period' | number[]` (weekdays, 0 = Sunday).
class RoutineShow extends Equatable {
  const RoutineShow._(this.word, this.days);
  const RoutineShow.weekdays(List<int> this.days) : word = null;
  static const daily = RoutineShow._('daily', null);
  static const period = RoutineShow._('period', null);

  factory RoutineShow.fromJson(Object? v) => switch (v) {
    'daily' => daily,
    'period' => period,
    final List<Object?> days => RoutineShow.weekdays([for (final d in days) (d! as num).toInt()]),
    _ => throw const FormatException('Unknown RoutineShow'),
  };

  final String? word;
  final List<int>? days;
  Object toJson() => word ?? days!;

  @override
  List<Object?> get props => [word, days];
}
''']
for name, vals in enums.items():
    o.append(f'enum {name} {{ {", ".join(vals)} }}\n')
for name, vals in WIRED.items():
    o.append(f"enum {name} implements Wired {{\n  {', '.join(f'''{k}('{v}')''' for k, v in vals.items())};\n\n  const {name}(this.wire);\n  @override\n  final String wire;\n}}\n")
for line in CLASSES.strip().splitlines():
    head, body = line.split(': ', 1)
    entry = head.endswith('*')
    cls = head.rstrip('*')
    fields = []
    for f in body.split(' | '):
        f, _, default = f.partition(' = ')
        nm, t = f.strip().split(' ')
        nm, _, key = nm.partition(':')
        opt = t.endswith('?')
        fields.append((nm, key or nm, t.rstrip('?'), opt, default.strip()))
    o.append(f'class {cls} extends {"Entry" if entry else "Model"} {{')
    o.append(f'  const {cls}({{')
    for nm, key, t, opt, d in fields:
        o.append(f'    {"" if opt or d else "required "}this.{nm}{" = " + d if d else ""},')
    o.append('  });\n')
    o.append(f'  factory {cls}.fromJson(Map<String, Object?> j) => {cls}(')
    for nm, key, t, opt, d in fields:
        e = f"j['{key}']"
        r = read(t, e)
        if opt: r = f'{e} == null ? null : {r}'
        elif d: r = f'{e} == null ? {d} : {r}'
        o.append(f'    {nm}: {r},')
    o.append('  );\n')
    for nm, key, t, opt, d in fields:
        if entry and nm == 'id': o.append('  @override')
        o.append(f'  final {dart(t)}{"?" if opt else ""} {nm};')
    o.append('\n  @override\n  Map<String, Object?> toJson() => {')
    for nm, key, t, opt, d in fields:
        if opt and t in PRIM: o.append(f"    '{key}': ?{nm},")
        elif opt: o.append(f"    if ({nm} case final v?) '{key}': {write(t, 'v')},")
        else: o.append(f"    '{key}': {write(t, nm)},")
    o.append('  };\n')
    o.append('  /// A field that can be absent takes a function, so that `end: () => null` clears it.')
    o.append(f'  {cls} copyWith({{')
    for nm, key, t, opt, d in fields:
        o.append(f'    {dart(t)}? {"Function()? " if opt else ""}{nm},')
    o.append(f'  }}) => {cls}(')
    for nm, key, t, opt, d in fields:
        o.append(f'    {nm}: {nm} == null ? this.{nm} : {nm}(),' if opt else f'    {nm}: {nm} ?? this.{nm},')
    o.append('  );\n}\n')
o.append('/// The tables of [AppData], in the order the web app writes them.\nenum Kind {')
o.append(',\n'.join(f'  {k}({c}.fromJson)' for k, c in KINDS) + ';\n')
o.append('  const Kind(this.fromJson);\n  final Entry Function(Map<String, Object?> json) fromJson;\n}\n')
o.append('class AppData extends Model {\n  const AppData({' + ''.join(f'\n    this.{k} = const [],' for k, _ in KINDS) + '\n  });\n')
o.append('  /// Rows of one kind, untyped: for storage and backup only.\n  factory AppData.fromLists(List<Entry> Function(Kind kind) rows) => AppData(')
o += [f'    {k}: List.unmodifiable(rows(Kind.{k}).cast<{c}>()),' for k, c in KINDS]
o.append('  );\n')
o += [f'  final List<{c}> {k};' for k, c in KINDS]
o.append('\n  List<Entry> of(Kind kind) => switch (kind) {')
o += [f'    Kind.{k} => {k},' for k, _ in KINDS]
o.append('  };\n\n  AppData copyWith({')
o += [f'    List<{c}>? {k},' for k, c in KINDS]
o.append('  }) => AppData(')
o += [f'    {k}: {k} ?? this.{k},' for k, _ in KINDS]
o.append('  );\n\n  @override\n  Map<String, Object?> toJson() => {for (final k in Kind.values) k.name: [for (final x in of(k)) x.toJson()]};\n}\n')
(Path(__file__).resolve().parent.parent / 'lib/domain/models.dart').write_text('\n'.join(o))
