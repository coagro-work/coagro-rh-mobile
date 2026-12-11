import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/toast.dart';
import '../data/payroll_api.dart';
import '../data/payroll_models.dart';
import 'payslips_screen.dart' show payslipStatusLabel, payslipTitle;

/// Opens a URL outside the app. A seam so tests can see what was opened.
typedef UrlOpener = Future<bool> Function(Uri url);

final urlOpenerProvider = Provider<UrlOpener>(
  (ref) =>
      (url) => launchUrl(url, mode: LaunchMode.externalApplication),
);

/// One payslip, laid out as the web's holerite: who pays and who is paid,
/// every line with its code and reference, the totals and the net, the
/// bases, the employer's contributions and the account the pay went to.
class PayslipDetailScreen extends ConsumerWidget {
  const PayslipDetailScreen({super.key, required this.payslipId});

  final int payslipId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payslip = ref.watch(payslipProvider(payslipId));
    final fallbackSymbol = ref.watch(currencySymbolProvider);
    final loaded = payslip.value;

    final Widget body;
    final error = payslip.error;
    if (loaded != null) {
      body = _HoleriteBody(
        holerite: loaded,
        symbol: loaded.currency ?? fallbackSymbol,
      );
    } else if (error != null) {
      body = ErrorStateCard(
        failure: error is ApiFailure ? error : const ApiUnknown(),
        onRetry: () => ref.invalidate(payslipProvider(payslipId)),
      );
    } else {
      body = const _DetailSkeleton();
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: loaded == null
                ? l10n.payrollPayslip
                : payslipTitle(loaded.summary),
            onBack: () => context.pop(),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// "—" where the web prints one: a field the employee record leaves empty.
String _orDash(String value) => value.isEmpty ? '—' : value;

String _date(DateTime? value) =>
    value == null ? '—' : DateFormat.yMd().format(value);

class _HoleriteBody extends StatelessWidget {
  const _HoleriteBody({required this.holerite, required this.symbol});

  final Holerite holerite;
  final String? symbol;

  String _money(double amount) =>
      Money(amount, symbol: symbol, cents: true).formatted;

  /// The figures without the symbol, as the holerite's columns print them.
  String _figure(double amount) => Money(amount, cents: true).formatted;

  @override
  Widget build(BuildContext context) {
    final summary = holerite.summary;
    final employee = holerite.employee;
    final bases = holerite.bases;
    final bank = holerite.bank;
    final issuedAt = DateFormat.yMd().add_Hm().format(DateTime.now());

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x18,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        _NetPayCard(
          payslipId: summary.id,
          net: _money(holerite.netPay),
          status: payslipStatusLabel(summary),
          paid: summary.paid,
        ),
        const SizedBox(height: AppSpace.x16),
        _CompanyCard(holerite: holerite),
        const SizedBox(height: AppSpace.x16),
        AppCard(
          child: _FactRows([
            (l10n.payrollEmployeeNo, _orDash(employee.badgeId)),
            (l10n.payrollName, _orDash(employee.name)),
            (l10n.payrollCpf, _orDash(employee.cpf)),
            (l10n.payrollJobPosition, _orDash(employee.jobPosition)),
            (l10n.payrollDepartment, _orDash(employee.department)),
            (l10n.payrollAdmissionDate, _date(employee.dateJoining)),
            (l10n.payrollPayDate, _date(holerite.payDate)),
            (
              l10n.payrollPeriod,
              '${_date(summary.startDate)} – ${_date(summary.endDate)}',
            ),
            (l10n.payrollStatus, payslipStatusLabel(summary)),
          ]),
        ),
        const SizedBox(height: AppSpace.x16),
        _LinesCard(
          key: const Key('holeriteEarnings'),
          label: l10n.payrollEarnings,
          labelColor: AppColors.success,
          lines: holerite.earnings,
          totalLabel: l10n.payrollTotalEarnings,
          total: holerite.totalEarnings,
          figure: _figure,
        ),
        const SizedBox(height: AppSpace.x12),
        _LinesCard(
          key: const Key('holeriteDeductions'),
          label: l10n.payrollDeductions,
          labelColor: AppColors.danger,
          amountColor: AppColors.danger,
          lines: holerite.deductions,
          totalLabel: l10n.payrollTotalDeductions,
          total: holerite.totalDeductions,
          figure: _figure,
        ),
        const SizedBox(height: AppSpace.x12),
        AppCard(
          key: const Key('holeriteNet'),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${l10n.payrollNetPay} →',
                  style: AppText.cardTitle.copyWith(fontSize: 14),
                ),
              ),
              Text(
                _money(holerite.netPay),
                style: AppText.mono.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandStrong,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EyebrowLabel(l10n.payrollCalculationBases),
              const SizedBox(height: AppSpace.x12),
              _FactRows([
                (
                  bases.hourly
                      ? l10n.payrollHourlyRate
                      : l10n.payrollContractSalary,
                  _figure(bases.contractWage),
                ),
                (l10n.payrollGrossPay, _figure(bases.grossPay)),
                (l10n.payrollIncomeTaxBase, _figure(bases.taxableGrossPay)),
                (l10n.payrollPaidDays, formatDays(bases.paidDays)),
                (l10n.payrollLopDays, formatDays(bases.unpaidDays)),
              ]),
            ],
          ),
        ),
        if (holerite.employerContributions.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x16),
          AppCard(
            key: const Key('holeriteEmployerContributions'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EyebrowLabel(l10n.payrollEmployerContributions),
                const SizedBox(height: AppSpace.x12),
                _FactRows([
                  for (final line in holerite.employerContributions)
                    (line.description, _figure(line.amount)),
                ]),
                Text(
                  l10n.payrollEmployerContributionsNote,
                  style: AppText.meta,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpace.x16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EyebrowLabel(l10n.payrollPaymentAccount),
              const SizedBox(height: AppSpace.x12),
              _FactRows([
                (l10n.payrollBank, _orDash(bank.bankName)),
                (l10n.payrollBranch, _orDash(bank.branch)),
                (l10n.payrollAccount, _orDash(bank.accountNumber)),
              ]),
              for (final note in holerite.notes) ...[
                const SizedBox(height: AppSpace.x6),
                Text(note, style: AppText.meta),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x16),
        Text(
          l10n.payrollIssuedAt(issuedAt),
          textAlign: TextAlign.center,
          style: AppText.meta,
        ),
      ],
    );
  }
}

/// The net that was paid, the payslip's status, and its PDF.
class _NetPayCard extends ConsumerStatefulWidget {
  const _NetPayCard({
    required this.payslipId,
    required this.net,
    required this.status,
    required this.paid,
  });

  final int payslipId;
  final String net;
  final String status;
  final bool paid;

  @override
  ConsumerState<_NetPayCard> createState() => _NetPayCardState();
}

class _NetPayCardState extends ConsumerState<_NetPayCard> {
  bool _opening = false;

  Future<void> _openPdf() async {
    setState(() => _opening = true);
    var opened = false;
    try {
      final url = await ref.read(payrollApiProvider).pdfLink(widget.payslipId);
      opened = await ref.read(urlOpenerProvider)(url);
    } on ApiFailure {
      opened = false;
    } catch (_) {
      // A platform without a browser to hand the link to.
      opened = false;
    }
    if (!mounted) return;
    setState(() => _opening = false);
    if (!opened) ref.read(toastProvider.notifier).show(l10n.payrollPdfFailed);
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: EyebrowLabel(l10n.payrollNetPay)),
              StatusChip(
                widget.status,
                tone: widget.paid ? StatusTone.success : StatusTone.info,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x10),
          Text(widget.net, style: AppText.heroNumber),
          const SizedBox(height: AppSpace.x14),
          AppButton(
            key: const Key('holeritePdf'),
            label: l10n.payrollDownloadPdf,
            icon: Icons.download_outlined,
            compact: true,
            onPressed: _opening ? null : _openPdf,
          ),
        ],
      ),
    );
  }
}

/// Who pays, and the month the payslip refers to.
class _CompanyCard extends StatelessWidget {
  const _CompanyCard({required this.holerite});

  final Holerite holerite;

  @override
  Widget build(BuildContext context) {
    final company = holerite.company;
    final summary = holerite.summary;
    final month = summary.sameMonth
        ? toBeginningOfSentenceCase(
            DateFormat('MMMM/yyyy').format(summary.endDate),
          )
        : '${_date(summary.startDate)} – ${_date(summary.endDate)}';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Logo(url: company.logoUrl),
              const SizedBox(width: AppSpace.x12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      company.name,
                      style: AppText.cardTitle.copyWith(fontSize: 15),
                    ),
                    if (company.addressLine.isNotEmpty)
                      Text(company.addressLine, style: AppText.meta),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: AppSpace.x20, color: AppColors.line2),
          EyebrowLabel(l10n.payrollStatement),
          const SizedBox(height: AppSpace.x6),
          Text(month, style: AppText.cardTitle.copyWith(fontSize: 17)),
          Text(l10n.payrollReferenceMonth, style: AppText.meta),
        ],
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.url});

  final String? url;

  static const _size = 44.0;

  @override
  Widget build(BuildContext context) {
    const fallback = SizedBox.square(
      dimension: _size,
      child: Icon(Icons.business_outlined, color: AppColors.ink4),
    );
    if (url == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.chip),
      child: Image.network(
        url!,
        width: _size,
        height: _size,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

/// Earnings or deductions: each line with its code and reference, then the
/// column's total.
class _LinesCard extends StatelessWidget {
  const _LinesCard({
    super.key,
    required this.label,
    required this.labelColor,
    required this.lines,
    required this.totalLabel,
    required this.total,
    required this.figure,
    this.amountColor,
  });

  final String label;
  final Color labelColor;
  final List<HoleriteLine> lines;
  final String totalLabel;
  final double total;
  final String Function(double) figure;
  final Color? amountColor;

  @override
  Widget build(BuildContext context) {
    final amountStyle = AppText.mono.copyWith(
      fontSize: 12.5,
      color: amountColor,
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EyebrowLabel(label, color: labelColor),
          const SizedBox(height: AppSpace.x12),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.x10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(line.description, style: AppText.body),
                        if (line.code.isNotEmpty || line.reference.isNotEmpty)
                          Text(
                            [
                              if (line.code.isNotEmpty)
                                l10n.payrollCode(line.code),
                              if (line.reference.isNotEmpty) line.reference,
                            ].join(' · '),
                            style: AppText.meta,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.x12),
                  Text(figure(line.amount), style: amountStyle),
                ],
              ),
            ),
          const Divider(height: AppSpace.x12, color: AppColors.line2),
          Row(
            children: [
              Expanded(
                child: Text(
                  totalLabel,
                  style: AppText.cardTitle.copyWith(fontSize: 13.5),
                ),
              ),
              Text(
                figure(total),
                style: amountStyle.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Label on the left, value on the right, one pair per line.
class _FactRows extends StatelessWidget {
  const _FactRows(this.rows);

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.x6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(label, style: AppText.meta)),
                const SizedBox(width: AppSpace.x12),
                // Expanded, not Flexible: the value is pushed to the right
                // edge, where the amounts in the other cards end.
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: AppText.body.copyWith(fontSize: 13.5),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();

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
        AppCard.skeleton(height: 150),
        SizedBox(height: AppSpace.x16),
        AppCard.skeleton(height: 130),
        SizedBox(height: AppSpace.x16),
        AppCard.skeleton(height: 220),
      ],
    );
  }
}
