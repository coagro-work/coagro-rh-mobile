/// Who is on leave, as the Team tab reads it from the server.
///
/// A leave whose cancellation is still waiting for a decision is in force:
/// Home's "on leave today" counts it, and Team showed the same person as
/// "not in".
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_mobile/core/api/error_interceptor.dart';
import 'package:horilla_mobile/features/team/data/team_api.dart';
import 'package:horilla_mobile/features/team/data/team_models.dart';
import 'package:intl/intl.dart';

class _Stub implements HttpClientAdapter {
  _Stub(this.routes);

  final Map<String, Object?> routes;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    jsonEncode(routes[options.path] ?? const {'results': []}),
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> leave(int employee, String status, String day) => {
  'id': employee,
  'employee_id': {'id': employee, 'full_name': 'Pessoa $employee'},
  'leave_type_id': {'id': 1, 'name': 'Férias'},
  'start_date': day,
  'end_date': day,
  'status': status,
};

void main() {
  test(
    'a pending cancellation still counts as on leave; a rejected one not',
    () async {
      final today = DateTime(2026, 3, 10);
      final day = DateFormat('yyyy-MM-dd').format(today);
      final dio = Dio(BaseOptions(baseUrl: 'https://hr.example.test/api/v1'))
        ..httpClientAdapter = _Stub({
          '/employee/employee-work-information/': {
            'results': [
              for (final id in [10, 11, 12])
                {'employee_id': id, 'reporting_manager_id': 1},
            ],
          },
          '/employee/list/employees/': {
            'results': [
              for (final id in [10, 11, 12])
                {
                  'id': id,
                  'employee_first_name': 'Pessoa',
                  'employee_last_name': '$id',
                },
            ],
          },
          '/leave/request/': {
            'results': [
              leave(10, 'approved', day),
              leave(11, 'cancel_requested', day),
              leave(12, 'rejected', day),
            ],
          },
        })
        ..interceptors.add(ErrorInterceptor());

      final team = await TeamApi(dio).fetchToday(selfId: 1, now: today);
      final state = {for (final m in team.members) m.id: m.state};

      expect(state[10], TeamState.onLeave);
      expect(state[11], TeamState.onLeave);
      expect(state[12], TeamState.notIn);
    },
  );
}
