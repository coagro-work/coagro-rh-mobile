/// My payslips: the list of released months and the holerite itself, with the
/// same content as the web's My Payslip page.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:horilla_mobile/core/theme/app_theme.dart';
import 'package:horilla_mobile/features/payroll/data/payroll_api.dart';
import 'package:horilla_mobile/features/payroll/ui/payslip_detail_screen.dart';
import 'package:horilla_mobile/features/payroll/ui/payslips_screen.dart';
import 'package:horilla_mobile/l10n/app_localizations.dart';
import 'package:horilla_mobile/shared/widgets/toast.dart';

import 'fake_payroll_server.dart';

Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen,
  List<Override> overrides, {
  double height = 874,
}) async {
  tester.view.physicalSize = Size(402 * 3, height * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: '/page',
    routes: [
      GoRoute(path: '/home', builder: (_, _) => const SizedBox()),
      GoRoute(path: '/page', builder: (_, _) => screen),
      GoRoute(
        path: '/requests/payslips/:id',
        builder: (_, state) => Text('opened ${state.pathParameters['id']}'),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        theme: buildAppTheme(),
        localizationsDelegates: const [
          AppL10n.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppL10n.supportedLocales,
        routerConfig: router,
        builder: (context, child) => ToastHost(child: child!),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  group('the list', () {
    testWidgets('the latest month leads, with its net and status', (
      tester,
    ) async {
      final server = FakePayrollServer(count: 3);
      await pumpScreen(tester, const PayslipsScreen(), [
        payrollApiProvider.overrideWithValue(server.api),
      ]);

      expect(find.text('LATEST · OCTOBER 2026'), findsOneWidget);
      expect(find.text(r'R$ 2,650.00'), findsOneWidget);
      expect(find.text('Net pay · Confirmed'), findsOneWidget);
      expect(server.requests, ['GET /payroll/my-payslips/']);
    });

    testWidgets('earlier months are grouped by year', (tester) async {
      await pumpScreen(tester, const PayslipsScreen(), [
        payrollApiProvider.overrideWithValue(FakePayrollServer(count: 14).api),
      ], height: 3000);

      expect(find.text('2026'), findsOneWidget);
      expect(find.text('2025'), findsOneWidget);
      expect(find.text('September 2026'), findsOneWidget);
      expect(find.text('September 2025'), findsOneWidget);
      expect(find.text('Paid'), findsNWidgets(13));
    });

    testWidgets('tapping a month opens its holerite', (tester) async {
      await pumpScreen(tester, const PayslipsScreen(), [
        payrollApiProvider.overrideWithValue(FakePayrollServer(count: 2).api),
      ]);

      await tester.tap(find.text('September 2026'));
      await tester.pumpAndSettle();

      expect(find.text('opened 299'), findsOneWidget);
    });

    testWidgets('with none released yet, says so', (tester) async {
      await pumpScreen(tester, const PayslipsScreen(), [
        payrollApiProvider.overrideWithValue(FakePayrollServer(count: 0).api),
      ]);

      expect(find.text('NO PAYSLIPS YET'), findsOneWidget);
    });

    testWidgets('a failed load offers a retry', (tester) async {
      await pumpScreen(tester, const PayslipsScreen(), [
        payrollApiProvider.overrideWithValue(
          FakePayrollServer(failList: true).api,
        ),
      ]);

      expect(find.text('COULD NOT LOAD'), findsOneWidget);
    });
  });

  group('the holerite', () {
    Future<List<Uri>> openHolerite(
      WidgetTester tester, {
      bool opens = true,
    }) async {
      final opened = <Uri>[];
      await pumpScreen(tester, const PayslipDetailScreen(payslipId: 298), [
        payrollApiProvider.overrideWithValue(FakePayrollServer().api),
        urlOpenerProvider.overrideWithValue((url) async {
          opened.add(url);
          return opens;
        }),
      ], height: 4000);
      return opened;
    }

    testWidgets('shows who pays, who is paid and the reference month', (
      tester,
    ) async {
      await openHolerite(tester);

      expect(find.text('October 2026'), findsOneWidget); // top bar
      expect(find.text('Coagro'), findsOneWidget);
      expect(
        find.text('BR-158, km 12 · Ronda Alta/RS · 99670-000'),
        findsOneWidget,
      );
      expect(find.text('PAY STATEMENT'), findsOneWidget);
      expect(find.text('October/2026'), findsOneWidget);
      for (final value in [
        '0012',
        'Ana Souza',
        '123.456.789-09',
        'Analista',
        'Financeiro',
        '3/15/2021',
        '11/5/2026',
        '10/1/2026 – 10/31/2026',
      ]) {
        expect(find.text(value), findsOneWidget, reason: value);
      }
    });

    testWidgets('every line, with code and reference, and both totals', (
      tester,
    ) async {
      await openHolerite(tester);

      final earnings = find.byKey(const Key('holeriteEarnings'));
      expect(
        find.descendant(of: earnings, matching: find.text('Salário-base')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: earnings,
          matching: find.text('Code 001 · 30 dias'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: earnings, matching: find.text('3,200.00')),
        findsOneWidget,
      );

      final deductions = find.byKey(const Key('holeriteDeductions'));
      for (final line in [
        'Faltas',
        'INSS',
        'Imposto de Renda (IRRF)',
        'Vale-transporte',
      ]) {
        expect(
          find.descendant(of: deductions, matching: find.text(line)),
          findsOneWidget,
          reason: line,
        );
      }
      expect(
        find.descendant(of: deductions, matching: find.text('Code 901')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: deductions, matching: find.text('550.00')),
        findsOneWidget,
      );

      expect(
        find.descendant(
          of: find.byKey(const Key('holeriteNet')),
          matching: find.text(r'R$ 2,650.00'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the bases, the employer share and the account', (
      tester,
    ) async {
      await openHolerite(tester);

      expect(find.text('Contract salary'), findsOneWidget);
      expect(find.text('Income tax base'), findsOneWidget);
      expect(find.text('3,050.00'), findsOneWidget);
      expect(find.text('Absence days'), findsOneWidget);

      final employer = find.byKey(const Key('holeriteEmployerContributions'));
      expect(
        find.descendant(of: employer, matching: find.text('FGTS')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: employer, matching: find.text('256.00')),
        findsOneWidget,
      );

      expect(find.text('Sicredi'), findsOneWidget);
      expect(find.text('0123'), findsOneWidget);
      expect(find.text('45678-9'), findsOneWidget);
      expect(
        find.text('Seu salário-base já tem 1 dias de faltas descontados.'),
        findsOneWidget,
      );
    });

    testWidgets('Download PDF opens the signed link outside the app', (
      tester,
    ) async {
      final opened = await openHolerite(tester);

      await tester.tap(find.byKey(const Key('holeritePdf')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(opened, hasLength(1));
      expect(opened.single.path, '/api/v1/payroll/my-payslips/298/pdf/');
      expect(opened.single.queryParameters['token'], isNotEmpty);
    });

    testWidgets('a PDF that cannot be opened says so', (tester) async {
      await openHolerite(tester, opens: false);

      await tester.tap(find.byKey(const Key('holeritePdf')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text("Couldn't open the PDF. Try again."), findsOneWidget);
    });
  });
}
