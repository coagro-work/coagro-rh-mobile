import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_mobile/features/payroll/data/payroll_models.dart';
import 'package:horilla_mobile/l10n/l10n.dart';
import 'package:intl/intl.dart';

Map<String, dynamic> _arb(String name) =>
    jsonDecode(File('lib/l10n/app_$name.arb').readAsStringSync())
        as Map<String, dynamic>;

/// Names inside {braces} at the top level of an ICU message, plus the
/// plural/select variable: what the generated method takes as arguments.
Set<String> _placeholders(String message) =>
    RegExp(r'\{(\w+)[,}]').allMatches(message).map((m) => m[1]!).toSet();

void main() {
  final en = _arb('en');
  final pt = _arb('pt');
  final keys = en.keys.where((k) => !k.startsWith('@')).toList();

  test('every message has a pt-BR translation', () {
    final missing = [
      for (final k in keys)
        if ((pt[k] as String?)?.trim().isEmpty ?? true) k,
    ];
    expect(missing, isEmpty);
    expect(
      pt.keys.where((k) => !k.startsWith('@') && !en.containsKey(k)),
      isEmpty,
      reason: 'pt has keys the template does not',
    );
  });

  // English-only grammar a translation may drop: approvalsItemOf takes the
  // English possessive ("Arun's"); pt says "licença de Arun" instead.
  const englishOnly = {'approvalsItemOf'};

  test('pt-BR messages use the same placeholders as English', () {
    final mismatched = [
      for (final k in keys.where(
        (k) => !k.startsWith('@@') && !englishOnly.contains(k),
      ))
        if (!const SetEquality().equals(
          _placeholders(en[k] as String),
          _placeholders(pt[k] as String),
        ))
          k,
    ];
    expect(mismatched, isEmpty);
  });

  group('running in pt-BR', () {
    setUp(() async {
      appLocale = const Locale('pt', 'BR');
      await initAppLocale();
    });
    tearDown(() {
      appLocale = const Locale('en');
      Intl.defaultLocale = null;
    });

    test('strings come from the pt catalog', () {
      expect(l10n.tabHome, 'Início');
      expect(l10n.commonApprove, 'Aprovar');
    });

    test('numbers use Brazilian separators', () {
      expect(const Money(1234.5).formatted, '1.234,50');
      expect(const Money(86420).formatted, '86.420');
      expect(localDecimal('1.5'), '1,5');
    });

    test('dates use Portuguese month names', () {
      expect(DateFormat('MMMM').format(DateTime(2026, 12, 9)), 'dezembro');
    });
  });
}

class SetEquality {
  const SetEquality();
  bool equals(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);
}
