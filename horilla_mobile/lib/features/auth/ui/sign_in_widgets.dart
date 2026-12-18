/// The pieces the sign-in views share.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/pressable.dart';

class SignInTitle extends StatelessWidget {
  const SignInTitle({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppText.appBarTitle.copyWith(
              fontSize: 28,
              letterSpacing: -0.8,
              height: 1.15,
            ),
          ),
        ),
        const SizedBox(height: AppSpace.x10),
        Text(
          subtitle,
          style: AppText.body.copyWith(fontSize: 15, color: AppColors.ink3),
        ),
      ],
    );
  }
}

enum SignInBannerTone { error, info }

/// A failure (red) or a piece of neutral news (blue), above the actions.
class SignInBanner extends StatelessWidget {
  const SignInBanner({
    super.key,
    required this.message,
    this.tone = SignInBannerTone.error,
  });

  final String message;
  final SignInBannerTone tone;

  @override
  Widget build(BuildContext context) {
    final error = tone == SignInBannerTone.error;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpace.x12),
        decoration: BoxDecoration(
          color: error ? AppColors.dangerBg : AppColors.infoBg,
          borderRadius: BorderRadius.circular(AppRadii.button),
          border: Border.all(
            color: error ? AppColors.dangerBorder : AppColors.infoBorder,
          ),
        ),
        child: Text(
          message,
          style: AppText.body.copyWith(
            color: error ? AppColors.danger : AppColors.infoInk,
          ),
        ),
      ),
    );
  }
}

/// An underlined text link, as the emergency entry is drawn on every NWERP
/// sign-in page.
class SignInLink extends StatelessWidget {
  const SignInLink({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinHitTarget),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Text(
              label,
              style: AppText.body.copyWith(
                fontSize: 13.5,
                color: AppColors.ink2,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.ink3,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SignInBackLink extends StatelessWidget {
  const SignInBackLink({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = AppL10n.of(context).signInBackToMethods;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinHitTarget),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.arrow_back, size: 18, color: AppColors.ink2),
              const SizedBox(width: AppSpace.x8),
              Text(
                label,
                style: AppText.body.copyWith(
                  fontSize: 14,
                  color: AppColors.ink2,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Unencrypted connections are permitted on a local network, but never
/// silently: the person signing in is told, every time.
class CleartextWarning extends StatelessWidget {
  const CleartextWarning({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.x10),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(AppRadii.button),
        border: Border.all(color: AppColors.warningBorder),
      ),
      child: Text(
        message,
        style: AppText.meta.copyWith(color: AppColors.warningInk),
      ),
    );
  }
}

/// "A product by NWERP", in the grey band every NWERP sign-in ends with.
class ProductFooter extends StatelessWidget {
  const ProductFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x28 - 2,
        vertical: AppSpace.x14,
      ),
      decoration: const BoxDecoration(
        color: AppColors.bg,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Semantics(
        label: '${l10n.signInProductOf} NWERP',
        excludeSemantics: true,
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              l10n.signInProductOf,
              style: AppText.body.copyWith(fontSize: 13, color: AppColors.ink3),
            ),
            const SizedBox(width: AppSpace.x8),
            Text(
              'NWERP',
              style: AppText.body.copyWith(
                fontSize: 13,
                color: AppColors.ink,
                fontWeight: FontWeight.w800,
                fontStyle: FontStyle.italic,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
