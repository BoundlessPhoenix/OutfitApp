import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/database/app_database.dart';

import '../../drift/app_database/generated/schema.dart';

void main() {
  test('a fresh database matches what the generated code expects', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.validateDatabaseSchema();
  });

  test('the code matches the committed schema v2', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final db = AppDatabase(await verifier.startAt(2));
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 2);
  });

  test('a v1 database migrates to the committed schema v2', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final db = AppDatabase(await verifier.startAt(1));
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 2);
  });
}
