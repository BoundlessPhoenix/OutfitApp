import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/app/app.dart';
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/database/connection.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/data/storage/app_storage.dart';

/// Opens storage and the database, then returns the app ready for `runApp`.
Future<Widget> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await AppStorage.open();
  await storage.sweepStaging();
  final database = AppDatabase(openAppDatabaseConnection(storage));
  return ProviderScope(
    overrides: [
      appStorageProvider.overrideWithValue(storage),
      appDatabaseProvider.overrideWithValue(database),
    ],
    child: const OutfitApp(),
  );
}
