import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bundled SQLite opens an in-memory database', () async {
    final executor = NativeDatabase.memory();
    await executor.ensureOpen(_NoUser());
    final rows = await executor.runSelect('SELECT sqlite_version() AS v', []);
    expect(rows.single['v'], isA<String>());
    await executor.close();
  });
}

class _NoUser extends QueryExecutorUser {
  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}
