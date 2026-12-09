import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:horilla_mobile/l10n/l10n.dart';

/// Runs before every test file: the suite asserts on the English source
/// strings, so the app's language is pinned to English here. Production
/// runs in pt-BR (see lib/l10n/l10n.dart).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  appLocale = const Locale('en');
  await testMain();
}
