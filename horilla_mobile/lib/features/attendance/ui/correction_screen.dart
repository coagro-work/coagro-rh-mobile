import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../data/attendance_api.dart';
import '../data/attendance_models.dart';
import '../data/correction_models.dart';
import '../../../shared/widgets/app_top_bar.dart';

/// Asking for a day's times to be corrected.
///
/// Reached from a day in the activity log, so the day itself is already
/// chosen -- this screen only edits its times and asks why.
class CorrectionScreen extends ConsumerStatefulWidget {
  const CorrectionScreen({super.key, required this.day});

  final AttendanceDay day;

  @override
  ConsumerState<CorrectionScreen> createState() => _CorrectionScreenState();
}

class _CorrectionScreenState extends ConsumerState<CorrectionScreen> {
  // The day's times come back as `09:00:00`; the server's form takes `09:00`.
  late final _clockIn = TextEditingController(text: _shown(widget.day.clockIn));
  late final _clockOut = TextEditingController(
    text: _shown(widget.day.clockOut),
  );
  final _reason = TextEditingController();

  Map<String, dynamic>? _original;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _reasonError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _clockIn.dispose();
    _clockOut.dispose();
    _reason.dispose();
    super.dispose();
  }

  /// The full row carries shift and work type, which the server's form
  /// requires even though a correction is not changing them.
  Future<void> _load() async {
    try {
      final day = await ref.read(attendanceApiProvider).fetchDay(widget.day.id);
      if (mounted) setState(() => _original = day);
    } on ApiFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static String _shown(String? time) =>
      AttendanceCorrection.hhmm(time) ?? time ?? '';

  /// `YYYY-MM-DD` as a calendar day; null when absent or unreadable.
  static DateTime? _dateFrom(Object? value) {
    final parsed = value is String ? DateTime.tryParse(value) : null;
    return parsed == null
        ? null
        : DateTime(parsed.year, parsed.month, parsed.day);
  }

  int? _idFrom(Object? value) => switch (value) {
    final int id => id,
    final Map map => map['id'] is int ? map['id'] as int : null,
    _ => null,
  };

  Future<void> _submit() async {
    final session = ref.read(sessionProvider);
    if (session == null) return;

    setState(() {
      _error = null;
      _reasonError = null;
    });

    final correction = AttendanceCorrection(
      attendanceId: widget.day.id,
      employeeId: session.user.id,
      attendanceDate: widget.day.date,
      clockIn: _clockIn.text.trim(),
      clockOut: _clockOut.text.trim(),
      reason: _reason.text,
      shiftId: _idFrom(_original?['shift_id']),
      workTypeId: _idFrom(_original?['work_type_id']),
      minimumHour: _original?['minimum_hour'] is String
          ? _original!['minimum_hour'] as String
          : widget.day.minimumHour,
      currentClockIn: widget.day.clockIn,
      currentClockOut: widget.day.clockOut,
      currentWorkedHour: _original?['attendance_worked_hour'] is String
          ? _original!['attendance_worked_hour'] as String
          : widget.day.workedHour,
      currentClockInDate: _dateFrom(_original?['attendance_clock_in_date']),
      currentClockOutDate: _dateFrom(_original?['attendance_clock_out_date']),
    );

    if (correction.clockIn.isEmpty) {
      setState(() => _error = l10n.attendanceErrorEnterStart);
      return;
    }
    if (!correction.timesValid) {
      setState(() => _error = l10n.attendanceError24h);
      return;
    }
    if (!correction.changesTimes) {
      setState(() => _error = l10n.attendanceErrorNothingChanged);
      return;
    }
    if (!correction.isValid) {
      setState(() => _reasonError = l10n.attendanceErrorReason);
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(attendanceApiProvider).requestCorrection(correction);
      ref.invalidate(attendanceOverviewProvider);
      if (mounted) context.pop(true);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        if (failure is ApiValidation) {
          _reasonError = failure.forField('request_description');
          _error = _reasonError == null ? failure.message : null;
        } else {
          _error = failure.message;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: l10n.attendanceRequestCorrection,
            onBack: () => context.pop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                AppSpace.x18,
                AppSpace.screen,
                AppSpace.scrollBottom,
              ),
              children: [
                if (_error != null) ...[
                  AppCard(
                    background: AppColors.dangerBg,
                    borderColor: AppColors.dangerBorder,
                    padding: const EdgeInsets.all(AppSpace.x12),
                    child: Text(
                      _error!,
                      style: AppText.body.copyWith(color: AppColors.danger),
                    ),
                  ),
                  const SizedBox(height: AppSpace.x14),
                ],

                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      EyebrowLabel(l10n.attendanceDay),
                      const SizedBox(height: AppSpace.x6),
                      Text(
                        DateFormat('EEEE d MMMM yyyy').format(widget.day.date),
                        style: AppText.cardTitle.copyWith(fontSize: 15),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpace.x14),
                Row(
                  children: [
                    Expanded(
                      child: _TimeField(
                        label: l10n.attendanceStarted,
                        controller: _clockIn,
                      ),
                    ),
                    const SizedBox(width: AppSpace.x10),
                    Expanded(
                      child: _TimeField(
                        label: l10n.attendanceFinished,
                        controller: _clockOut,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.x6),
                Text(l10n.attendanceTimeHint, style: AppText.meta),

                const SizedBox(height: AppSpace.x18),
                EyebrowLabel(l10n.commonReason),
                const SizedBox(height: AppSpace.x10),
                AppCard(
                  borderColor: _reasonError == null
                      ? AppColors.line
                      : AppColors.danger,
                  child: TextField(
                    controller: _reason,
                    maxLines: 4,
                    style: AppText.body,
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: l10n.attendanceReasonHint,
                    ),
                  ),
                ),
                if (_reasonError != null) ...[
                  const SizedBox(height: AppSpace.x6),
                  Text(
                    _reasonError!,
                    style: AppText.meta.copyWith(color: AppColors.danger),
                  ),
                ],

                const SizedBox(height: AppSpace.x12),
                Text(l10n.attendanceManagerReviews, style: AppText.meta),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.screen),
              child: AppButton(
                label: _busy
                    ? l10n.commonSubmitting
                    : l10n.attendanceRequestCorrection,
                onPressed: _busy || _loading ? null : _submit,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({required this.label, required this.controller});

  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x14,
        vertical: AppSpace.x10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EyebrowLabel(label),
          const SizedBox(height: AppSpace.x4),
          TextField(
            controller: controller,
            keyboardType: TextInputType.datetime,
            style: AppText.mono.copyWith(fontSize: 15),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: '09:00',
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }
}
