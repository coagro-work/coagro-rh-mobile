import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/scope.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_filter_chip.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/pressable.dart';
import '../data/request_models.dart';
import '../data/requests_api.dart';

enum _Filter { all, pending, closed }

class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key});

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final inbox = ref.watch(requestInboxProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: l10n.requestsTitle,
            trailing: _MenuButton(onTap: () => _openMenu(context)),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async => ref.refresh(requestInboxProvider.future),
              child: _body(
                inbox.value ?? RequestInbox.empty,
                loading: inbox.value == null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(RequestInbox inbox, {required bool loading}) {
    final visible = switch (_filter) {
      _Filter.all => inbox.requests,
      _Filter.pending => inbox.open,
      _Filter.closed => inbox.closed,
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x16,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        Row(
          children: [
            AppFilterChip(
              label: l10n.requestsFilterAll(inbox.requests.length),
              selected: _filter == _Filter.all,
              onTap: () => setState(() => _filter = _Filter.all),
            ),
            const SizedBox(width: AppSpace.x8),
            AppFilterChip(
              label: l10n.requestsFilterPending(inbox.open.length),
              selected: _filter == _Filter.pending,
              onTap: () => setState(() => _filter = _Filter.pending),
            ),
            const SizedBox(width: AppSpace.x8),
            AppFilterChip(
              label: l10n.requestsFilterClosed,
              selected: _filter == _Filter.closed,
              onTap: () => setState(() => _filter = _Filter.closed),
            ),
          ],
        ),

        const SizedBox(height: AppSpace.x20),
        if (loading) ...[
          const AppCard.skeleton(height: 120),
          const SizedBox(height: AppSpace.x12),
          const AppCard.skeleton(height: 120),
        ] else if (visible.isEmpty)
          _EmptyRequests(filter: _filter)
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.line2),
                  _RequestRow(request: visible[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }

  void _openMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      // Without this a sheet is capped at about half the screen, and whatever
      // does not fit is cut off. With it the sheet grows to fit its options and
      // scrolls only when the screen is shorter than they are.
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.hero),
        ),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.x20,
            0,
            AppSpace.x20,
            AppSpace.x20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.requestsMenuHeading,
                style: AppText.appBarTitle.copyWith(fontSize: 18),
              ),
              const SizedBox(height: AppSpace.x16),
              _CreateOption(
                icon: Icons.schedule_outlined,
                title: l10n.requestsMenuShiftWorkType,
                subtitle: l10n.requestsMenuShiftWorkTypeSubtitle,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.push('/requests/shift-request');
                },
              ),
              const SizedBox(height: AppSpace.x10),
              _CreateOption(
                icon: Icons.receipt_long_outlined,
                title: l10n.commonReimbursement,
                subtitle: l10n.requestsMenuReimbursementSubtitle,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.push('/requests/reimburse');
                },
              ),
              const SizedBox(height: AppSpace.x10),
              _CreateOption(
                icon: Icons.devices_outlined,
                title: l10n.requestsKindAsset,
                subtitle: l10n.requestsMenuAssetSubtitle,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.push('/requests/asset');
                },
              ),
              // Leave and pay are not requests to raise but places to go, so
              // they sit apart from the three above.
              if (Modules.leave || Modules.payroll) ...[
                const SizedBox(height: AppSpace.x16),
                const Divider(height: 1, color: AppColors.line2),
                const SizedBox(height: AppSpace.x16),
              ],
              if (Modules.leave)
                _CreateOption(
                  icon: Icons.beach_access_outlined,
                  title: l10n.requestsMenuApplyLeave,
                  subtitle: l10n.requestsMenuApplyLeaveSubtitle,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    // Leave lives on the Time tab, as it does from Home.
                    context.go('/time/leave/apply');
                  },
                ),
              if (Modules.leave && Modules.payroll)
                const SizedBox(height: AppSpace.x10),
              if (Modules.payroll)
                _CreateOption(
                  icon: Icons.payments_outlined,
                  title: l10n.requestsMenuPayslips,
                  subtitle: l10n.requestsMenuPayslipsSubtitle,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    context.push('/requests/payslips');
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The three-line menu at the top right; one door instead of two buttons.
class _MenuButton extends StatelessWidget {
  const _MenuButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: l10n.requestsMenuButton,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: SizedBox(
          width: kMinHitTarget,
          height: kMinHitTarget,
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                boxShadow: AppShadows.floating,
              ),
              child: const Icon(Icons.menu, size: 20, color: AppColors.ink),
            ),
          ),
        ),
      ),
    );
  }
}

class _CreateOption extends StatelessWidget {
  const _CreateOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title, $subtitle',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpace.x14),
          decoration: BoxDecoration(
            color: AppColors.bg2,
            borderRadius: BorderRadius.circular(AppRadii.card),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.iconTile),
                ),
                child: Icon(icon, size: 20, color: AppColors.brandStrong),
              ),
              const SizedBox(width: AppSpace.x12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppText.cardTitle.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppText.meta),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.ink4),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.request});

  final WorkRequest request;

  @override
  Widget build(BuildContext context) {
    final meta = [
      if (request.date != null) DateFormat('d MMM').format(request.date!),
      if (request.detail != null) request.detail!,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x16,
        vertical: AppSpace.x12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EyebrowLabel(request.kind.label),
                const SizedBox(height: AppSpace.x6),
                Text(
                  request.title,
                  style: AppText.cardTitle.copyWith(fontSize: 14),
                ),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.x4),
                  Text(meta, style: AppText.meta),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpace.x8),
          StatusChip(request.state.label, tone: _tone(request.state)),
        ],
      ),
    );
  }

  StatusTone _tone(RequestState state) => switch (state) {
    RequestState.approved => StatusTone.success,
    RequestState.rejected => StatusTone.danger,
    RequestState.cancelled => StatusTone.neutral,
    RequestState.pending => StatusTone.warning,
  };
}

class _EmptyRequests extends StatelessWidget {
  const _EmptyRequests({required this.filter});

  final _Filter filter;

  @override
  Widget build(BuildContext context) {
    final message = switch (filter) {
      _Filter.pending => l10n.requestsEmptyPending,
      _Filter.closed => l10n.requestsEmptyClosed,
      _Filter.all => l10n.requestsEmptyAll,
    };

    return AppCard(child: Text(message, style: AppText.body));
  }
}
