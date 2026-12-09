/// The app's language, and a context-free way to reach its strings.
///
/// The app speaks one language per run, like the Coagro RH web interface
/// (which serves its configured language whatever the browser asks for):
/// pt-BR in production. Tests set [appLocale] to English in
/// test/flutter_test_config.dart so their finders keep matching the source
/// strings.
///
/// Widgets may use either `AppL10n.of(context)` or [l10n]; models, enums and
/// API failures have no BuildContext and use [l10n]. Because the language
/// never changes while the app runs, the two always agree.
library;

import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

/// The language the app runs in. Change it only before [runApp].
Locale appLocale = const Locale('pt', 'BR');

/// Strings for [appLocale].
AppL10n get l10n => lookupAppL10n(appLocale);

/// Points intl's DateFormat/NumberFormat at [appLocale] and loads its date
/// symbols, so "MMMM" gives "dezembro" rather than "December". Call before
/// [runApp].
Future<void> initAppLocale() async {
  final tag = appLocale.toString(); // pt_BR
  await initializeDateFormatting(tag);
  Intl.defaultLocale = tag;
}

/// [fixed] is a number as `toStringAsFixed` writes it ("1.5"); returns it
/// with the app language's decimal separator ("1,5" in pt-BR).
String localDecimal(String fixed) =>
    fixed.replaceFirst('.', NumberFormat().symbols.DECIMAL_SEP);
