import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/fresh_data.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../data/payroll_api.dart';
import '../data/payroll_models.dart';

/// My payslips: the months HR has released, as on the web -- the latest up
/// top, the rest grouped by year.
class PayslipsScreen extends StatelessWidget {
  const PayslipsScreen({super.key});

  /// Opening it again shows the payslips as they are now.
  @override
  Widget build(BuildContext context) => RefreshOnOpen(
    providers: [payslipsProvider],
    child: const _PayslipsView(),
  );
}

class _PayslipsView extends ConsumerWidget {
  const _PayslipsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payslips = ref.watch(payslipsProvider);
    final fallbackSymbol = ref.watch(currencySymbolProvider);

    final Widget body;
    final data = payslips.value;
    final error = payslips.error;
    if (data != null) {
      body = _PayslipsBody(list: data, symbol: data.currency ?? fallbackSymbol);
    } else if (error != null) {
      body = ErrorStateCard(
        failure: error is ApiFailure ? error : const ApiUnknown(),
        onRetry: () => ref.invalidate(payslipsProvider),
      );
    } else {
      body = const _PayslipsSkeleton();
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: l10n.payrollTitle,
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/home'),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async => ref.refresh(payslipsProvider.future),
              child: body,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Outubro 2026" for a whole month, the dates for any other span.
String payslipTitle(PayslipSummary payslip) {
  if (payslip.sameMonth) {
    return toBeginningOfSentenceCase(
      DateFormat('MMMM yyyy').format(payslip.endDate),
    );
  }
  final dates = DateFormat.yMd();
  return '${dates.format(payslip.startDate)} – ${dates.format(payslip.endDate)}';
}

String payslipStatusLabel(PayslipSummary payslip) =>
    payslip.paid ? l10n.payrollStatusPaid : l10n.payrollStatusConfirmed;

class _PayslipsBody extends StatelessWidget {
  const _PayslipsBody({required this.list, required this.symbol});

  final PayslipList list;
  final String? symbol;

  @override
  Widget build(BuildContext context) {
    final payslips = list.items;
    if (payslips.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpace.screen),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EyebrowLabel(l10n.payrollEmptyTitle),
                const SizedBox(height: AppSpace.x8),
                Text(l10n.payrollEmptyBody, style: AppText.body),
              ],
            ),
          ),
        ],
      );
    }

    final latest = payslips.first;
    final years = <int, List<PayslipSummary>>{};
    for (final payslip in payslips.skip(1)) {
      years.putIfAbsent(payslip.endDate.year, () => []).add(payslip);
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x12,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        Text(l10n.payrollIntro, style: AppText.meta),
        const SizedBox(height: AppSpace.x14),
        _LatestPayslipHero(payslip: latest, symbol: symbol),
        if (years.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x20),
          SectionHeader(title: l10n.payrollEarlierPayslips),
          for (final MapEntry(key: year, value: rows) in years.entries) ...[
            const SizedBox(height: AppSpace.x12),
            EyebrowLabel('$year'),
            const SizedBox(height: AppSpace.x8),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) const Divider(height: 1, color: AppColors.line2),
                    _PayslipRow(payslip: rows[i], symbol: symbol),
                  ],
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _LatestPayslipHero extends StatelessWidget {
  const _LatestPayslipHero({required this.payslip, required this.symbol});

  final PayslipSummary payslip;
  final String? symbol;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => context.push('/requests/payslips/${payslip.id}'),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpace.x20),
          decoration: BoxDecoration(
            color: AppColors.ink,
            borderRadius: BorderRadius.circular(AppRadii.hero),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.payrollLatest(payslipTitle(payslip).toUpperCase()),
                style: AppText.eyebrow.copyWith(color: AppColors.onDark2),
              ),
              const SizedBox(height: AppSpace.x12),
              Text(
                Money(payslip.netPay, symbol: symbol, cents: true).formatted,
                style: AppText.heroNumber.copyWith(color: AppColors.surface),
              ),
              const SizedBox(height: AppSpace.x4),
              Text(
                '${l10n.payrollNetPay} · ${payslipStatusLabel(payslip)}',
                style: AppText.meta.copyWith(color: AppColors.onDark2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PayslipRow extends StatelessWidget {
  const _PayslipRow({required this.payslip, required this.symbol});

  final PayslipSummary payslip;
  final String? symbol;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.push('/requests/payslips/${payslip.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.x16,
          vertical: AppSpace.x14,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    payslipTitle(payslip),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.cardTitle.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(payslipStatusLabel(payslip), style: AppText.meta),
                ],
              ),
            ),
            Text(
              Money(payslip.netPay, symbol: symbol, cents: true).formatted,
              style: AppText.mono.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: AppSpace.x6),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.ink4),
          ],
        ),
      ),
    );
  }
}

class _PayslipsSkeleton extends StatelessWidget {
  const _PayslipsSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x18,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: const [
        AppCard.skeleton(height: 140),
        SizedBox(height: AppSpace.x20),
        AppCard.skeleton(height: 160),
      ],
    );
  }
}
