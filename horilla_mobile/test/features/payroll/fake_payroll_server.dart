/// A stand-in for the server's My Payslips endpoints, and what it was asked.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:horilla_mobile/core/api/error_interceptor.dart';
import 'package:horilla_mobile/features/payroll/data/payroll_api.dart';

/// One holerite as `/payroll/my-payslips/<id>/` sends it: the same blocks the
/// web's My Payslip page renders.
Map<String, Object?> holeriteBody({int id = 298}) => {
  'id': id,
  'start_date': '2026-10-01',
  'end_date': '2026-10-31',
  'status': 'paid',
  'net_pay': 2650.0,
  'same_month': true,
  'pay_date': '2026-11-05',
  'currency': r'R$',
  'company': {
    'name': 'Coagro',
    'address': 'BR-158, km 12',
    'city': 'Ronda Alta',
    'state': 'RS',
    'zip': '99670-000',
    'logo_url': null,
  },
  'employee': {
    'badge_id': '0012',
    'name': 'Ana Souza',
    'cpf': '123.456.789-09',
    'job_position': 'Analista',
    'department': 'Financeiro',
    'date_joining': '2021-03-15',
  },
  'earnings': [
    {
      'code': '001',
      'description': 'Salário-base',
      'reference': '30 dias',
      'amount': 3000.0,
    },
    {
      'code': '',
      'description': 'Horas extras',
      'reference': '',
      'amount': 200.0,
    },
  ],
  'deductions': [
    {
      'code': '',
      'description': 'Faltas',
      'reference': '1 dias',
      'amount': 150.0,
    },
    {'code': '901', 'description': 'INSS', 'reference': '', 'amount': 250.0},
    {
      'code': '',
      'description': 'Imposto de Renda (IRRF)',
      'reference': '',
      'amount': 50.0,
    },
    {
      'code': '',
      'description': 'Vale-transporte',
      'reference': '',
      'amount': 100.0,
    },
  ],
  'total_earnings': 3200.0,
  'total_deductions': 550.0,
  'bases': {
    'contract_wage': 3000.0,
    'hourly': false,
    'gross_pay': 3200.0,
    'taxable_gross_pay': 3050.0,
    'paid_days': 30.0,
    'unpaid_days': 1.0,
  },
  'employer_contributions': [
    {'description': 'FGTS', 'amount': 256.0},
  ],
  'bank': {
    'bank_name': 'Sicredi',
    'branch': '0123',
    'account_number': '45678-9',
  },
  'notes': ['Seu salário-base já tem 1 dias de faltas descontados.'],
};

/// [count] released payslips, newest first, one a month back from October
/// 2026; the newest is confirmed, the rest paid.
List<Map<String, Object?>> samplePayslips(int count) => [
  for (var i = 0; i < count; i++)
    {
      'id': 300 - i,
      'start_date': _date(DateTime(2026, 10 - i, 1)),
      'end_date': _date(DateTime(2026, 11 - i, 0)),
      'status': i == 0 ? 'confirmed' : 'paid',
      'net_pay': 2650.0 - i,
    },
];

String _date(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

class FakePayrollServer implements HttpClientAdapter {
  FakePayrollServer({int count = 14, this.failList = false})
    : rows = samplePayslips(count);

  final List<Map<String, Object?>> rows;

  /// Answers the list with a server error.
  final bool failList;

  /// Every request, as "METHOD path".
  final requests = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path.replaceFirst('/api/v1', '');
    requests.add('${options.method} $path');

    if (path == '/payroll/my-payslips/') {
      if (failList) return _json({'detail': 'boom'}, 500);
      return _json({'currency': r'R$', 'results': rows}, 200);
    }
    final pdf = RegExp(
      r'^/payroll/my-payslips/(\d+)/pdf-link/$',
    ).firstMatch(path);
    if (pdf != null && options.method == 'POST') {
      return _json({
        'url':
            'https://hr.example.test/api/v1/payroll/my-payslips/${pdf[1]}/pdf/?token=t',
        'expires_in': 300,
      }, 200);
    }
    final one = RegExp(r'^/payroll/my-payslips/(\d+)/$').firstMatch(path);
    if (one != null) {
      return _json(holeriteBody(id: int.parse(one[1]!)), 200);
    }
    return _json({'detail': 'Not found.'}, 404);
  }

  ResponseBody _json(Object body, int status) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}

  PayrollApi get api {
    final dio = Dio(BaseOptions(baseUrl: 'https://hr.example.test/api/v1'))
      ..httpClientAdapter = this
      ..interceptors.add(ErrorInterceptor());
    return PayrollApi(dio);
  }
}
