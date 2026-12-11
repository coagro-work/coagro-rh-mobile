/// Payroll: money formatting and holerite parsing.
///
/// Money is the one place in this app where a rendering mistake is
/// immediately visible and immediately alarming, so the formatter gets the
/// most attention -- particularly the currency symbol, which is per-install
/// and must never be guessed.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_mobile/features/auth/data/auth_models.dart';
import 'package:horilla_mobile/features/payroll/data/payroll_models.dart';

import 'fake_payroll_server.dart';

void main() {
  group('money formatting', () {
    test('thousands are grouped', () {
      expect(const Money(86420).formatted, '86,420');
      expect(const Money(1234567).formatted, '1,234,567');
      expect(const Money(999).formatted, '999');
      expect(const Money(1000).formatted, '1,000');
    });

    test('whole amounts do not carry empty decimals', () {
      expect(const Money(4000).formatted, '4,000');
      expect(const Money(0).formatted, '0');
    });

    test('real decimals are kept', () {
      expect(const Money(1234.5).formatted, '1,234.50');
      expect(const Money(99.99).formatted, '99.99');
    });

    test('negatives keep their sign outside the digits', () {
      expect(const Money(-1500).formatted, '-1,500');
    });

    test('unrounded server floats round to cents', () {
      // pay_head_data holds raw floats such as 3333.3333333333335.
      expect(const Money(3333.3333333333335).formatted, '3,333.33');
      expect(const Money(21666.666666666668).formatted, '21,666.67');
    });

    test('a fraction that rounds up carries into the whole part', () {
      expect(const Money(2999.9999).formatted, '3,000');
      expect(const Money(100.996).formatted, '101');
      expect(const Money(-0.001).formatted, '0');
    });

    test('the symbol is used when the server provides one', () {
      expect(const Money(86420, symbol: r'$').formatted, r'$86,420');
      expect(const Money(86420, symbol: '₹').formatted, '₹86,420');
      expect(const Money(86420, symbol: '€').formatted, '€86,420');
    });

    test('a holerite always prints cents, and R\$ is spaced off', () {
      expect(const Money(4000, cents: true).formatted, '4,000.00');
      expect(const Money(0, cents: true).formatted, '0.00');
      expect(
        const Money(3412.5, symbol: r'R$', cents: true).formatted,
        r'R$ 3,412.50',
      );
    });

    test('an unknown currency renders the number alone, never a guess', () {
      // PayrollSettings.currency_symbol is per-install and defaults to '$'.
      // Showing a payslip in the wrong currency is worse than showing none.
      expect(const Money(86420).formatted, '86,420');
      expect(const Money(86420, symbol: '').formatted, '86,420');
    });
  });

  group('capabilities carry the currency', () {
    test('a symbol is read when present', () {
      final caps = Capabilities.fromJson({
        'role': 'employee',
        'permissions': const {},
        'features': const {},
        'currency_symbol': '₹',
      });
      expect(caps.currencySymbol, '₹');
    });

    test('absence stays null rather than defaulting', () {
      final caps = Capabilities.fromJson({
        'role': 'employee',
        'permissions': const {},
        'features': const {},
      });
      expect(caps.currencySymbol, isNull);
    });

    test('an empty string is treated as absent', () {
      final caps = Capabilities.fromJson({
        'role': 'employee',
        'permissions': const {},
        'features': const {},
        'currency_symbol': '',
      });
      expect(caps.currencySymbol, isNull);
    });
  });

  group('payslip list parsing', () {
    test('keeps the currency and every released month, in server order', () {
      final list = PayslipList.fromJson({
        'currency': r'R$',
        'results': [
          {
            'id': 9,
            'start_date': '2026-10-01',
            'end_date': '2026-10-31',
            'status': 'paid',
            'net_pay': 2650.0,
          },
          {
            'id': 8,
            'start_date': '2026-09-01',
            'end_date': '2026-09-15',
            'status': 'confirmed',
            'net_pay': 1200,
          },
        ],
      });
      expect(list.currency, r'R$');
      expect(list.items.map((p) => p.id), [9, 8]);
      expect(list.items.first.paid, isTrue);
      expect(list.items.first.sameMonth, isTrue);
      expect(list.items.last.paid, isFalse);
      expect(list.items.last.netPay, 1200);
    });

    test('a row without dates or id is dropped, not shown blank', () {
      final list = PayslipList.fromJson({
        'results': [
          {'id': 7, 'net_pay': 100},
          {'start_date': '2026-10-01', 'end_date': '2026-10-31'},
        ],
      });
      expect(list.items, isEmpty);
      expect(list.currency, isNull);
    });

    test('anything but a map reads as no payslips', () {
      expect(PayslipList.fromJson(null).items, isEmpty);
      expect(PayslipList.fromJson(const []).items, isEmpty);
    });
  });

  group('holerite parsing', () {
    test('every block of the web holerite comes through', () {
      final h = Holerite.fromJson(holeriteBody())!;
      expect(h.summary.id, 298);
      expect(h.currency, r'R$');
      expect(h.payDate, DateTime(2026, 11, 5));
      expect(h.company.name, 'Coagro');
      expect(
        h.company.addressLine,
        'BR-158, km 12 · Ronda Alta/RS · 99670-000',
      );
      expect(h.employee.cpf, '123.456.789-09');
      expect(h.employee.jobPosition, 'Analista');
      expect(h.employee.dateJoining, DateTime(2021, 3, 15));
      expect(h.earnings.first.code, '001');
      expect(h.earnings.first.reference, '30 dias');
      expect(h.deductions.map((l) => l.description), [
        'Faltas',
        'INSS',
        'Imposto de Renda (IRRF)',
        'Vale-transporte',
      ]);
      expect(h.bases.taxableGrossPay, 3050);
      expect(h.bases.unpaidDays, 1);
      expect(h.employerContributions.single.description, 'FGTS');
      expect(h.bank.accountNumber, '45678-9');
      expect(h.notes, hasLength(1));
    });

    test('the columns close on the net that was paid', () {
      final h = Holerite.fromJson(holeriteBody())!;
      final earned = h.earnings.fold<double>(0, (t, l) => t + l.amount);
      final taken = h.deductions.fold<double>(0, (t, l) => t + l.amount);
      expect(earned, h.totalEarnings);
      expect(taken, h.totalDeductions);
      expect(h.totalEarnings - h.totalDeductions, h.netPay);
    });

    test('missing blocks read as empty, not as a crash', () {
      final h = Holerite.fromJson({
        'id': 1,
        'start_date': '2026-10-01',
        'end_date': '2026-10-31',
        'net_pay': 0,
      })!;
      expect(h.earnings, isEmpty);
      expect(h.employee.name, isEmpty);
      expect(h.company.addressLine, isEmpty);
      expect(h.bank.bankName, isEmpty);
      expect(h.payDate, isNull);
    });

    test('a body that is not a payslip is rejected', () {
      expect(Holerite.fromJson({'detail': 'Not found.'}), isNull);
      expect(Holerite.fromJson(null), isNull);
    });
  });
}
