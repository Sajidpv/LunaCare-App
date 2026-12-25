/// Colour scopes. Port of src/lib/section.ts.
///
/// A scope changes only the ground and action colours; bleeding, fertile and warning colours
/// are the same everywhere. A new screen gets its scope from the profile's stage, or from its
/// path in [pcosPaths].
library;

import 'models.dart';

enum SectionScope { pcos, pregnancy, first }

const pcosPaths = ['/signs', '/food', '/movement'];

/// The stage colours the whole app; discreet mode stays neutral.
SectionScope? sectionFor(Profile? profile, String path, {required bool discreet}) {
  if (profile == null || discreet) return null;
  return switch (profile.stage) {
    Stage.pregnant => SectionScope.pregnancy,
    Stage.firstPeriods => SectionScope.first,
    Stage.cycling => pcosPaths.contains(path) ? SectionScope.pcos : null,
  };
}
