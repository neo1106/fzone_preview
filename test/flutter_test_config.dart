import 'dart:async';

import 'package:fzone_preview/ui/backdrop.dart';
import 'package:fzone_preview/ui/kit.dart';

/// Runs before every test file. The animated page background repeats forever, which would stop
/// `pumpAndSettle` from settling, so tests run with it still (it is covered by its own test).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AppBackdrop.animate = false;
  AsyncBody.autoRefresh = false; // background polling has its own test
  await testMain();
}
