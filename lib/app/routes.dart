/// Every address of the app, and who may open it.
library;

import '../domain/models.dart';
import 'session.dart';

/// Paths are the web app's, so old bookmarks and links keep working (go_router drops the
/// trailing slash that the old ones had).
abstract final class Routes {
  static const today = '/';
  static const calendar = '/calendar';
  static const cycles = '/cycles';
  static const kit = '/kit';
  static const settings = '/settings';
  static const about = '/about';
  static const learn = '/learn';
  static const cup = '/cup';
  static const daily = '/daily';
  static const doctor = '/doctor';
  static const food = '/food';
  static const movement = '/movement';
  static const signs = '/signs';
  static const visits = '/visits';
  static const contacts = '/contacts';
  static const method = '/method';
  static const weeks = '/weeks';
  static const weeksChecks = '/weeks/checks';
  static const weeksFood = '/weeks/food';
  static const weeksLabour = '/weeks/labour';
  static const weeksMoves = '/weeks/moves';
  static const weeksTimer = '/weeks/timer';
  static const welcome = '/welcome';

  /// Also what the server's own 403 answer opens.
  static const forbidden = '/403';

  static const tabs = [today, calendar, cycles, kit];

  /// Must match web/.htaccess and web/_redirects; test/app/routes_test.dart compares.
  static const all = [
    today, calendar, cycles, kit, settings, about, learn, cup, daily, doctor, food, movement, signs, visits, contacts, method,
    weeks, weeksChecks, weeksFood, weeksLabour, weeksMoves, weeksTimer, welcome, forbidden, //
  ];

  /// `/settings#privacy` and so on.
  static String settingsView(String view) => '$settings#$view';
}

final _odd = RegExp(r'[\\\x00-\x1f\x7f]');

/// [location] if it is an address inside this app, else null. Whatever comes from outside (the
/// address bar, a link from another app) passes here first, so nothing can send her elsewhere.
/// No route takes an address as a parameter, so there is no "next page" to abuse either.
String? insideLocation(Uri location) {
  if (location.hasScheme || location.hasAuthority) return null;
  final path = location.path;
  if (!path.startsWith('/') || path.startsWith('//') || path.length > 200) return null;
  String plain;
  try {
    plain = Uri.decodeFull(path);
  } on ArgumentError {
    return null;
  } on FormatException {
    return null;
  }
  if (plain.startsWith('//') || plain.contains('..') || _odd.hasMatch(plain)) return null;
  return location.toString();
}

/// Where to go instead of [location], or null to stay. Pure, so every case has a test.
///
/// Locked, loading and broken storage need no redirect: the gate in app.dart then draws its
/// own screen in place of the router, so no page exists behind it, and the address is kept.
String? guard(SessionState state, Uri location) {
  if (insideLocation(location) == null) return state.onboarded ? Routes.today : Routes.welcome;
  if (!state.ready) return null;
  final path = location.path.length > 1 && location.path.endsWith('/') ? location.path.substring(0, location.path.length - 1) : location.path;
  if (path == Routes.forbidden) return null;
  // An address that does not exist says so, before and after the welcome steps.
  if (!Routes.all.contains(path)) return null;
  if (!state.onboarded) return path == Routes.welcome ? null : Routes.welcome;
  return path == Routes.welcome ? Routes.today : null;
}

/// Why a page may not be opened by this profile; null when it may. Checked every time her data
/// changes, not only on opening. The page itself is not built.
///
/// Only the pregnancy pages are closed as a whole, as in the web app ("Another stage sees this
/// line and nothing else: for privacy, and after a loss"). /method, /cup, /food and /movement
/// show their own text for an age or setting, and keep doing so.
String? forbiddenReason(AppSession session, String path) {
  if ((path == Routes.weeks || path.startsWith('${Routes.weeks}/')) && session.profile.stage != Stage.pregnant) return 'pg.notForYou';
  return null;
}
