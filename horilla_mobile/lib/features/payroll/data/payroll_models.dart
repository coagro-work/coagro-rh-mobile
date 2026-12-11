/// Payroll models: the holerite, as the web's My Payslip page lays it out.
///
/// The server sends the holerite already worked out (payroll/methods/
/// holerite.py on the web side): every line with its code, description and
/// reference, the totals, the net that was actually paid, the bases, the
/// employer's own contributions and the bank account. Nothing here calculates
/// pay; the app shows what the web shows.
library;

import 'package:intl/intl.dart';

/// How money is rendered.
///
/// The symbol comes from the server (`PayrollSettings.currency_symbol`, per
/// install), never assumed.
class Money {
  const Money(this.amount, {this.symbol, this.cents = false});

  final double amount;
  final String? symbol;

  /// Always two decimals, as a holerite prints them: 1.234,00 rather than
  /// 1.234. Off, decimals show only when they carry information.
  final bool cents;

  String get formatted {
    final value = _grouped(amount, cents);
    if (symbol == null || symbol!.isEmpty) return value;
    // "R$ 1.234,56", as the web writes it; a one-character symbol such as $
    // sits against the number.
    return symbol!.length > 1 ? '$symbol $value' : '$symbol$value';
  }

  /// Thousands separators in the app language: 1,234.50 in English,
  /// 1.234,50 in pt-BR.
  ///
  /// Rounds to whole cents first; splitting the float and rounding its
  /// fraction would turn 2999.9999 into "2,999.100".
  static String _grouped(double value, bool cents) {
    final total = (value.abs() * 100).round();
    final whole = total ~/ 100;
    final fraction = total % 100;

    final symbols = NumberFormat().symbols;
    final digits = whole.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write(symbols.GROUP_SEP);
      }
      buffer.write(digits[i]);
    }

    final text = fraction > 0 || cents
        ? '$buffer${symbols.DECIMAL_SEP}${fraction.toString().padLeft(2, '0')}'
        : buffer.toString();
    return total > 0 && value < 0 ? '-$text' : text;
  }
}

/// One month in the list: enough to find it and see what was paid.
class PayslipSummary {
  const PayslipSummary({
    required this.id,
    required this.startDate,
    required this.endDate,
    required this.netPay,
    this.status,
  });

  final int id;
  final DateTime startDate;
  final DateTime endDate;
  final double netPay;

  /// `confirmed` or `paid`: the only payslips an employee is shown.
  final String? status;

  bool get paid => status == 'paid';

  /// A payslip for a whole month is named by that month; one for another
  /// span (a part month, a fortnight) by its dates.
  bool get sameMonth =>
      startDate.year == endDate.year && startDate.month == endDate.month;

  static PayslipSummary? fromJson(Object? value) {
    if (value is! Map) return null;
    final startDate = _toDate(value['start_date']);
    final endDate = _toDate(value['end_date']);
    final id = value['id'];
    if (startDate == null || endDate == null || id is! int) return null;
    return PayslipSummary(
      id: id,
      startDate: startDate,
      endDate: endDate,
      netPay: _toDouble(value['net_pay']) ?? 0,
      status: _text(value['status']),
    );
  }
}

/// The employee's released payslips, newest first, and the currency they are in.
class PayslipList {
  const PayslipList({required this.items, this.currency});

  final List<PayslipSummary> items;
  final String? currency;

  static PayslipList fromJson(Object? value) {
    if (value is! Map) return const PayslipList(items: []);
    final raw = value['results'];
    final items = raw is List
        ? raw.map(PayslipSummary.fromJson).whereType<PayslipSummary>().toList()
        : <PayslipSummary>[];
    return PayslipList(items: items, currency: _text(value['currency']));
  }
}

/// One row of the holerite table.
class HoleriteLine {
  const HoleriteLine({
    required this.description,
    required this.amount,
    this.code = '',
    this.reference = '',
  });

  final String code;
  final String description;

  /// What the amount was worked out on: "30 dias", "12%", "10:00".
  final String reference;
  final double amount;

  static HoleriteLine? fromJson(Object? value) {
    if (value is! Map) return null;
    final description = _text(value['description']);
    final amount = _toDouble(value['amount']);
    if (description == null || amount == null) return null;
    return HoleriteLine(
      code: _text(value['code']) ?? '',
      description: description,
      reference: _text(value['reference']) ?? '',
      amount: amount,
    );
  }
}

class HoleriteCompany {
  const HoleriteCompany({
    this.name = '',
    this.address = '',
    this.city = '',
    this.state = '',
    this.zip = '',
    this.logoUrl,
  });

  final String name;
  final String address;
  final String city;
  final String state;
  final String zip;
  final String? logoUrl;

  /// "Rua X, 100 · Cidade/UF · CEP", as the web's header line.
  String get addressLine {
    final place = [city, state].where((p) => p.isNotEmpty).join('/');
    return [address, place, zip].where((p) => p.isNotEmpty).join(' · ');
  }

  static HoleriteCompany fromJson(Object? value) {
    if (value is! Map) return const HoleriteCompany();
    return HoleriteCompany(
      name: _text(value['name']) ?? '',
      address: _text(value['address']) ?? '',
      city: _text(value['city']) ?? '',
      state: _text(value['state']) ?? '',
      zip: _text(value['zip']) ?? '',
      logoUrl: _text(value['logo_url']),
    );
  }
}

class HoleriteEmployee {
  const HoleriteEmployee({
    this.badgeId = '',
    this.name = '',
    this.cpf = '',
    this.jobPosition = '',
    this.department = '',
    this.dateJoining,
  });

  final String badgeId;
  final String name;
  final String cpf;
  final String jobPosition;
  final String department;
  final DateTime? dateJoining;

  static HoleriteEmployee fromJson(Object? value) {
    if (value is! Map) return const HoleriteEmployee();
    return HoleriteEmployee(
      badgeId: _text(value['badge_id']) ?? '',
      name: _text(value['name']) ?? '',
      cpf: _text(value['cpf']) ?? '',
      jobPosition: _text(value['job_position']) ?? '',
      department: _text(value['department']) ?? '',
      dateJoining: _toDate(value['date_joining']),
    );
  }
}

/// The figures the month was calculated on.
class HoleriteBases {
  const HoleriteBases({
    this.contractWage = 0,
    this.hourly = false,
    this.grossPay = 0,
    this.taxableGrossPay = 0,
    this.paidDays = 0,
    this.unpaidDays = 0,
  });

  /// The contract salary, or the rate per hour when [hourly].
  final double contractWage;
  final bool hourly;
  final double grossPay;

  /// The income tax base (base de cálculo do IRRF).
  final double taxableGrossPay;
  final double paidDays;
  final double unpaidDays;

  static HoleriteBases fromJson(Object? value) {
    if (value is! Map) return const HoleriteBases();
    return HoleriteBases(
      contractWage: _toDouble(value['contract_wage']) ?? 0,
      hourly: value['hourly'] == true,
      grossPay: _toDouble(value['gross_pay']) ?? 0,
      taxableGrossPay: _toDouble(value['taxable_gross_pay']) ?? 0,
      paidDays: _toDouble(value['paid_days']) ?? 0,
      unpaidDays: _toDouble(value['unpaid_days']) ?? 0,
    );
  }
}

class HoleriteBank {
  const HoleriteBank({
    this.bankName = '',
    this.branch = '',
    this.accountNumber = '',
  });

  final String bankName;
  final String branch;
  final String accountNumber;

  static HoleriteBank fromJson(Object? value) {
    if (value is! Map) return const HoleriteBank();
    return HoleriteBank(
      bankName: _text(value['bank_name']) ?? '',
      branch: _text(value['branch']) ?? '',
      accountNumber: _text(value['account_number']) ?? '',
    );
  }
}

/// One payslip, laid out as a holerite: the same content as the web's.
class Holerite {
  const Holerite({
    required this.summary,
    required this.earnings,
    required this.deductions,
    required this.totalEarnings,
    required this.totalDeductions,
    this.currency,
    this.payDate,
    this.company = const HoleriteCompany(),
    this.employee = const HoleriteEmployee(),
    this.bases = const HoleriteBases(),
    this.employerContributions = const [],
    this.bank = const HoleriteBank(),
    this.notes = const [],
  });

  final PayslipSummary summary;
  final String? currency;
  final DateTime? payDate;
  final HoleriteCompany company;
  final HoleriteEmployee employee;
  final List<HoleriteLine> earnings;
  final List<HoleriteLine> deductions;
  final double totalEarnings;
  final double totalDeductions;
  final HoleriteBases bases;

  /// What the company pays on top of the salary (FGTS and the like). Not
  /// taken off the employee's pay.
  final List<HoleriteLine> employerContributions;
  final HoleriteBank bank;

  /// Already in the user's language, from the server.
  final List<String> notes;

  /// The net that was paid. Earnings minus deductions always add up to it.
  double get netPay => summary.netPay;

  static Holerite? fromJson(Object? value) {
    if (value is! Map) return null;
    final summary = PayslipSummary.fromJson(value);
    if (summary == null) return null;
    final notes = value['notes'];
    return Holerite(
      summary: summary,
      currency: _text(value['currency']),
      payDate: _toDate(value['pay_date']),
      company: HoleriteCompany.fromJson(value['company']),
      employee: HoleriteEmployee.fromJson(value['employee']),
      earnings: _lines(value['earnings']),
      deductions: _lines(value['deductions']),
      totalEarnings: _toDouble(value['total_earnings']) ?? 0,
      totalDeductions: _toDouble(value['total_deductions']) ?? 0,
      bases: HoleriteBases.fromJson(value['bases']),
      employerContributions: _lines(value['employer_contributions']),
      bank: HoleriteBank.fromJson(value['bank']),
      notes: notes is List
          ? notes.map(_text).whereType<String>().toList()
          : const [],
    );
  }

  static List<HoleriteLine> _lines(Object? value) {
    if (value is! List) return const [];
    return value.map(HoleriteLine.fromJson).whereType<HoleriteLine>().toList();
  }
}

/// "21" for whole days, "10,5" for a half day (in the app language).
String formatDays(double value) => value == value.roundToDouble()
    ? value.round().toString()
    : NumberFormat.decimalPattern().format(value);

String? _text(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

DateTime? _toDate(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

double? _toDouble(Object? value) => switch (value) {
  final double d => d,
  final int i => i.toDouble(),
  final String s => double.tryParse(s),
  _ => null,
};
