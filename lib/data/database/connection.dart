import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:outfit_app/data/storage/app_storage.dart';

/// Opens the on-device database on a background isolate.
QueryExecutor openAppDatabaseConnection(AppStorage storage) =>
    NativeDatabase.createInBackground(File(storage.databasePath));
