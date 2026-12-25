import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/data/backup.dart';
import 'package:lunacare/data/validate.dart';

const today = '2026-12-22';
const exportedAt = '2026-12-22T10:00:00.000Z';

BackupRead read(ParsedBackup result) {
  expect(result is BackupRefused ? '${result.reason.name} ${result.field}' : 'read', 'read');
  return result as BackupRead;
}

BackupError reason(ParsedBackup result) => (result as BackupRefused).reason;

/// The bad field of a refused file.
String? field(ParsedBackup result) {
  expect(reason(result), BackupError.invalid);
  return (result as BackupRefused).field;
}

String? badField(Result<Object> result) => result is BadField ? (result as BadField<Object>).field : null;
