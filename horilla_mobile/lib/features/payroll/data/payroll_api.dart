import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import 'payroll_models.dart';

/// The signed-in employee's own payslips, as the web's My Payslip page shows
/// them: only theirs, and only once HR has confirmed or paid the month.
class PayrollApi {
  PayrollApi(this._dio);

  final Dio _dio;

  Future<PayslipList> fetchMyPayslips() => _guard(() async {
    final response = await _dio.get<dynamic>('/payroll/my-payslips/');
    return PayslipList.fromJson(response.data);
  });

  Future<Holerite> fetchHolerite(int id) => _guard(() async {
    final response = await _dio.get<dynamic>('/payroll/my-payslips/$id/');
    final holerite = Holerite.fromJson(response.data);
    if (holerite == null) throw const ApiIncompatibleServer();
    return holerite;
  });

  /// A short-lived address of the payslip's PDF, to open outside the app:
  /// the browser that opens it has no token, so the link carries its own.
  Future<Uri> pdfLink(int id) => _guard(() async {
    final response = await _dio.post<dynamic>(
      '/payroll/my-payslips/$id/pdf-link/',
    );
    final body = response.data;
    final url = body is Map ? body['url'] : null;
    final uri = url is String ? Uri.tryParse(url) : null;
    if (uri == null) throw const ApiIncompatibleServer();
    return uri;
  });

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }
}

final payrollApiProvider = Provider<PayrollApi>(
  (ref) => PayrollApi(ref.watch(apiClientProvider).dio),
);

/// The employee's released payslips, newest first.
class PayslipsController extends AsyncNotifier<PayslipList> {
  @override
  Future<PayslipList> build() =>
      ref.watch(payrollApiProvider).fetchMyPayslips();
}

final payslipsProvider = AsyncNotifierProvider<PayslipsController, PayslipList>(
  PayslipsController.new,
);

final payslipProvider = FutureProvider.family<Holerite, int>((ref, id) {
  return ref.watch(payrollApiProvider).fetchHolerite(id);
});

/// The configured currency symbol from the sign-in capabilities, for when a
/// response does not carry its own.
final currencySymbolProvider = Provider<String?>((ref) {
  return ref.watch(sessionProvider)?.capabilities.currencySymbol;
});
