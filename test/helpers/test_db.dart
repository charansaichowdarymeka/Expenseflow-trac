import 'dart:io';

import 'package:expensetracker/db/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Points sqflite at a desktop (FFI) SQLite build with a throwaway directory,
/// so tests can use the real [AppDatabase] without a device.
///
/// Call once per test file from `setUpAll`. [AppDatabase] is a singleton, so
/// call [resetTestDatabase] from `setUp` to start each test with empty tables.
Future<void> setUpTestDatabase() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  final dir = await Directory.systemTemp.createTemp('expenseflow_test_');
  await databaseFactory.setDatabasesPath(dir.path);
  await AppDatabase.instance.init();
}

/// Clears user data and restores default settings between tests.
Future<void> resetTestDatabase() async {
  final db = AppDatabase.instance;
  await db.deleteAllData();
  await db.setCurrency('USD');
}
