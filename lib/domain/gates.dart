/// Who is offered perimenopause notes and body notes. Port of src/lib/gates.ts.
library;

import 'age.dart';
import 'models.dart';

/// `ask`: an unknown age is asked, never assumed.
enum Gate { hidden, ask, ok }

/// Adults only.
Gate periGate(Profile profile, ISODate today) {
  if (profile.stage != Stage.cycling || isMinor(profile, today)) return Gate.hidden;
  final adult = profile.products?.adult;
  if (profile.birthYear != null || (adult ?? false)) return Gate.ok;
  return adult == false ? Gate.hidden : Gate.ask;
}

/// The same gate as intimacy.
bool bodyGate(Profile profile, ISODate today) => profile.stage == Stage.cycling && !isMinor(profile, today);
