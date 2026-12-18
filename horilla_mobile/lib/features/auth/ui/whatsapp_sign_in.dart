/// Sign-in with a code sent on WhatsApp: the CPF or WhatsApp number of an
/// approved self sign-up, then the code. The same two steps as the website.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_inset_field.dart';
import 'sign_in_widgets.dart';

class WhatsAppSignIn extends ConsumerStatefulWidget {
  const WhatsAppSignIn({
    super.key,
    required this.rawHost,
    required this.onSignedIn,
    required this.onServerFailure,
    required this.onMessagesCleared,
  });

  /// The server as typed on the screen, read when the code is asked for.
  final String Function() rawHost;
  final VoidCallback onSignedIn;

  /// Failures about the server itself (unreachable, wrong address), which
  /// the screen shows against its server field.
  final void Function(ApiFailure failure) onServerFailure;
  final VoidCallback onMessagesCleared;

  @override
  ConsumerState<WhatsAppSignIn> createState() => _WhatsAppSignInState();
}

class _WhatsAppSignInState extends ConsumerState<WhatsAppSignIn> {
  final _login = TextEditingController();
  final _code = TextEditingController();

  PendingWhatsAppSignIn? _pending;
  bool _busy = false;
  String? _error;
  String? _notice;
  String? _loginError;
  String? _codeError;

  Timer? _ticker;
  int _resendLeft = 0;

  @override
  void dispose() {
    _ticker?.cancel();
    _login.dispose();
    _code.dispose();
    super.dispose();
  }

  void _startCountdown(int seconds) {
    _ticker?.cancel();
    _resendLeft = seconds;
    if (seconds <= 0) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _resendLeft = _resendLeft > 0 ? _resendLeft - 1 : 0);
      if (_resendLeft == 0) timer.cancel();
    });
  }

  void _reset() {
    _error = null;
    _notice = null;
    _loginError = null;
    _codeError = null;
    widget.onMessagesCleared();
  }

  /// Field-level failures stay here; server-level ones go to the screen.
  void _fail(ApiFailure failure, {required bool onCode}) {
    switch (failure) {
      case ApiIncompatibleServer():
      case ApiNetwork():
      case ApiTimeout():
      case ApiTls():
        widget.onServerFailure(failure);
      case ApiValidation():
      case ApiNotFound():
        if (onCode) {
          _codeError = failure.message;
        } else {
          _loginError = failure.message;
        }
      default:
        // A sign-up still waiting for HR, a throttle, the server failing.
        _error = failure.message;
    }
  }

  Future<void> _requestCode() async {
    final l10n = AppL10n.of(context);
    setState(_reset);
    if (_login.text.trim().isEmpty) {
      setState(() => _loginError = l10n.whatsAppLoginRequired);
      return;
    }
    setState(() => _busy = true);
    try {
      final pending = await ref
          .read(sessionProvider.notifier)
          .requestWhatsAppCode(
            rawHost: widget.rawHost(),
            login: _login.text.trim(),
          );
      if (!mounted) return;
      setState(() {
        _pending = pending;
        _code.clear();
        _notice = pending.challenge.notice;
        _startCountdown(pending.challenge.resendWait);
      });
    } on ApiFailure catch (failure) {
      if (mounted) setState(() => _fail(failure, onCode: false));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    final pending = _pending;
    if (pending == null) return;
    final l10n = AppL10n.of(context);
    setState(() {
      _reset();
      _busy = true;
    });
    try {
      final next = await ref
          .read(sessionProvider.notifier)
          .resendWhatsAppCode(pending);
      if (!mounted) return;
      setState(() {
        _pending = next;
        _code.clear();
        _notice = next.challenge.notice ?? l10n.whatsAppResent;
        _startCountdown(next.challenge.resendWait);
      });
    } on ApiFailure catch (failure) {
      if (mounted) setState(() => _fail(failure, onCode: true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final pending = _pending;
    if (pending == null) return;
    final l10n = AppL10n.of(context);
    setState(_reset);
    final code = _code.text.replaceAll(RegExp(r'\D'), '');
    if (code.length != 6) {
      setState(() => _codeError = l10n.whatsAppCodeRequired);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(sessionProvider.notifier)
          .verifyWhatsAppCode(pending, code);
      if (mounted) widget.onSignedIn();
    } on ApiFailure catch (failure) {
      if (mounted) setState(() => _fail(failure, onCode: true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _changeLogin() {
    _ticker?.cancel();
    setState(() {
      _reset();
      _pending = null;
      _resendLeft = 0;
      _code.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final pending = _pending;

    final messages = [
      if (_error != null) ...[
        SignInBanner(message: _error!),
        const SizedBox(height: AppSpace.x14),
      ],
      if (_notice != null) ...[
        SignInBanner(message: _notice!, tone: SignInBannerTone.info),
        const SizedBox(height: AppSpace.x14),
      ],
    ];

    if (pending == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SignInTitle(
            title: l10n.whatsAppTitle,
            subtitle: l10n.whatsAppSubcopy,
          ),
          const SizedBox(height: AppSpace.x28),
          ...messages,
          AppInsetField(
            label: l10n.whatsAppLoginLabel,
            controller: _login,
            keyboardType: TextInputType.phone,
            errorText: _loginError,
            autofillHints: const [AutofillHints.telephoneNumber],
          ),
          const SizedBox(height: AppSpace.x20),
          AppButton(
            label: _busy ? l10n.whatsAppSending : l10n.whatsAppSendCode,
            tone: AppButtonTone.ink,
            onPressed: _busy ? null : _requestCode,
          ),
        ],
      );
    }

    final minutes = _resendLeft ~/ 60;
    final seconds = (_resendLeft % 60).toString().padLeft(2, '0');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SignInTitle(
          title: l10n.whatsAppCodeTitle,
          subtitle: l10n.whatsAppCodeSentTo(
            pending.challenge.sentTo,
            pending.challenge.validMinutes,
          ),
        ),
        const SizedBox(height: AppSpace.x28),
        ...messages,
        AppInsetField(
          label: l10n.whatsAppCodeLabel,
          controller: _code,
          keyboardType: TextInputType.number,
          errorText: _codeError,
          autofillHints: const [AutofillHints.oneTimeCode],
        ),
        const SizedBox(height: AppSpace.x20),
        AppButton(
          label: _busy ? l10n.signInBusy : l10n.signInAction,
          tone: AppButtonTone.ink,
          onPressed: _busy ? null : _verify,
        ),
        const SizedBox(height: AppSpace.x12),
        AppButton(
          label: _resendLeft > 0
              ? l10n.whatsAppResendIn('$minutes:$seconds')
              : l10n.whatsAppResend,
          tone: AppButtonTone.quiet,
          onPressed: _busy || _resendLeft > 0 ? null : _resend,
        ),
        const SizedBox(height: AppSpace.x12),
        SignInLink(
          label: l10n.whatsAppChangeLogin,
          onTap: _busy ? null : _changeLogin,
        ),
      ],
    );
  }
}
