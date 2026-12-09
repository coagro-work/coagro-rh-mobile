import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/api/server_mode.dart';
import '../../../core/auth/biometric_lock.dart';
import '../../../core/auth/session.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/pressable.dart';
import '../data/profile_api.dart';

final _appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version} (${info.buildNumber})';
});

class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final version = ref.watch(_appVersionProvider).value;
    final canEdit = ref.watch(canEditProfileProvider);
    final biometricAvailable =
        ref.watch(biometricAvailableProvider).value ?? false;
    final biometricEnabled = ref.watch(biometricEnabledProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: l10n.employeeMeTitle,
            trailing: canEdit
                ? TopBarAction(
                    label: l10n.commonEdit,
                    onTap: () => context.push('/me/personal-information'),
                  )
                : null,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                AppSpace.x6,
                AppSpace.screen,
                AppSpace.scrollBottom,
              ),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      AppAvatar(name: session?.user.fullName ?? '?', size: 56),
                      const SizedBox(width: AppSpace.x14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              session?.user.fullName ?? l10n.employeeSignedOut,
                              style: AppText.appBarTitle.copyWith(
                                fontSize: 18,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: AppSpace.x4),
                            Text(
                              _roleLabel(session?.capabilities.role),
                              style: AppText.meta,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                if (session != null && session.mode == ServerMode.compat) ...[
                  const SizedBox(height: AppSpace.x12),
                  // Older servers (Horilla 1, and 2.0-2.1.7) work, but a few
                  // things behave differently. Saying so here means nobody --
                  // the person, or support -- is left guessing why.
                  AppCard(
                    padding: const EdgeInsets.all(AppSpace.x12),
                    child: Text(l10n.employeeCompatNotice, style: AppText.meta),
                  ),
                ],

                if (session != null && session.isCleartext) ...[
                  const SizedBox(height: AppSpace.x12),
                  // Never invisible: an unencrypted connection stays visible
                  // for as long as it is in use, not just at sign-in.
                  AppCard(
                    background: AppColors.warningBg,
                    borderColor: AppColors.warningBorder,
                    padding: const EdgeInsets.all(AppSpace.x12),
                    child: Text(
                      l10n.employeeNotEncrypted,
                      style: AppText.meta.copyWith(
                        color: AppColors.warningInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: AppSpace.x14),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _Row(
                        label: l10n.employeePersonalInformation,
                        // Offered only when the server says self-service
                        // editing is on. A form that always fails is worse
                        // than no form.
                        value: canEdit ? null : l10n.employeeHrOwned,
                        onTap: canEdit
                            ? () => context.push('/me/personal-information')
                            : null,
                      ),
                      const Divider(height: 1, color: AppColors.line2),
                      _Row(
                        label: l10n.employeeNotifications,
                        onTap: () => context.go('/home/notifications'),
                      ),
                      if (session != null && session.faceDetectionEnabled) ...[
                        const Divider(height: 1, color: AppColors.line2),
                        _Row(
                          label: l10n.faceEnrolmentTitle,
                          onTap: () => context.push('/me/face-enrolment'),
                        ),
                      ],
                      if (biometricAvailable) ...[
                        const Divider(height: 1, color: AppColors.line2),
                        _SwitchRow(
                          label: l10n.employeeBiometricUnlock,
                          value: biometricEnabled,
                          onChanged: (value) => ref
                              .read(biometricEnabledProvider.notifier)
                              .set(value),
                        ),
                      ],
                      const Divider(height: 1, color: AppColors.line2),
                      _Row(
                        label: l10n.employeeServer,
                        value: _hostOnly(session?.host) ?? '—',
                      ),
                      const Divider(height: 1, color: AppColors.line2),
                      _Row(
                        label: l10n.employeeSignOut,
                        valueColor: AppColors.danger,
                        onTap: () =>
                            ref.read(sessionProvider.notifier).signOut(),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpace.x20),
                // Honest about what this build does and does not do, rather
                // than leaving someone hunting for a tab that is not there.
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      EyebrowLabel(l10n.employeeInThisVersion),
                      const SizedBox(height: AppSpace.x8),
                      Text(l10n.employeeVersionScope, style: AppText.body),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpace.x20),
                Center(
                  child: Text(
                    // The host is already a row above; the footer names only
                    // the app and its build.
                    ['Horilla HR', ?version].join(' · '),
                    textAlign: TextAlign.center,
                    style: AppText.mono.copyWith(
                      fontSize: 11,
                      color: AppColors.ink4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// "https://hr.acme.com" -> "hr.acme.com", for the footer caption.
  static String? _hostOnly(String? host) =>
      host == null ? null : Uri.tryParse(host)?.host;

  String _roleLabel(String? role) => switch (role) {
    'hrexec' => l10n.employeeRoleHrExecutive,
    'manager' => l10n.employeeRoleManager,
    _ => l10n.commonEmployee,
  };
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppText.body.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: AppColors.surface,
            activeTrackColor: AppColors.brandStrong,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, this.value, this.valueColor, this.onTap});

  final String label;
  final String? value;
  final Color? valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: AppSpace.x14,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppText.body.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: valueColor ?? AppColors.ink,
              ),
            ),
          ),
          if (value != null)
            Flexible(
              // Align, or the value sits at the start of its half of the row:
              // an Expanded label and a Flexible value split the width evenly.
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  value!,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.meta.copyWith(fontSize: 13),
                ),
              ),
            ),
          if (onTap != null && value == null)
            const Icon(Icons.chevron_right, size: 18, color: AppColors.ink4),
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(scale: 0.99, onTap: onTap, child: row),
    );
  }
}
