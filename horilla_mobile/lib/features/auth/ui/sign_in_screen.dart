import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/api/host.dart';
import '../../../core/auth/session.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_inset_field.dart';
import '../../../shared/widgets/coagro_mark.dart';
import '../../../shared/widgets/pressable.dart';
import '../data/keycloak_auth.dart';
import 'sign_in_widgets.dart';
import 'whatsapp_sign_in.dart';

/// Screen 1 of the handoff, in the layout every NWERP sign-in shares: the
/// ways in that go through the organisation's identity (CoagroID, Microsoft,
/// the WhatsApp code), and, set apart beneath them, the emergency entry with
/// the local username and password for the instance's administrators.
///
/// Server the app signs in to. Overridable at build time with
/// `--dart-define=HORILLA_HOST=...`. On the web this matters: the public demo
/// does not answer CORS, so a browser build left on it can only ever show
/// "no connection". And `flutter run` serves each run from a new port, which
/// wipes the remembered server.
const String kDefaultHost = String.fromEnvironment(
  'HORILLA_HOST',
  defaultValue: 'https://hr.demo.horilla.com',
);

enum _View { methods, whatsapp, admin }

/// Which way in is running, so only that button says "Signing in…".
enum _Busy { coagroId, microsoft, admin }

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, this.onSignedIn});

  final VoidCallback? onSignedIn;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  // Prefilled with the public demo. An app whose first screen demands a
  // server address nobody has is the most likely way a store review fails as
  // "unable to review", and it saves everyone else typing a URL on a phone.
  // Editable, and the https:// default still applies once it is cleared.
  final _host = TextEditingController(text: kDefaultHost);
  final _username = TextEditingController();
  final _password = TextEditingController();

  _View _view = _View.methods;
  _Busy? _busy;
  String? _formError;

  /// Neutral news, not a failure: a cancelled sign-in.
  String? _formNotice;
  String? _hostError;
  String? _usernameError;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    _openOnLastServer();
    // The cleartext warning is derived from the host text, so the field has
    // to drive a rebuild -- a TextEditingController changing does not by
    // itself repaint anything outside the TextField.
    _host.addListener(_onHostChanged);
  }

  void _onHostChanged() => setState(() {});

  /// Starts on the server last signed in to, rather than the public demo. Not
  /// when the person has already changed the field by the time it is read.
  Future<void> _openOnLastServer() async {
    final last = await ref.read(lastHostStoreProvider).read();
    if (!mounted || last == null || _host.text != kDefaultHost) return;
    _host.text = last;
  }

  @override
  void dispose() {
    _host.removeListener(_onHostChanged);
    _host.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Warn about an unencrypted connection as it is typed, not after sign-in.
  bool get _isCleartext {
    final result = normaliseHost(_host.text);
    return result.isValid && result.isCleartext;
  }

  void _clearMessages() {
    _formError = null;
    _formNotice = null;
    _hostError = null;
    _usernameError = null;
    _passwordError = null;
  }

  void _show(_View view) {
    setState(() {
      _clearMessages();
      _view = view;
    });
  }

  /// Where a failure of the Coagro RH server is said. Each case needs its
  /// own words: an unreachable host and a refused sign-in are both "it
  /// didn't work" to someone who is not told otherwise.
  void _applyFailure(ApiFailure failure, {String? badCredentials}) {
    switch (failure) {
      case ApiIncompatibleServer():
      case ApiNetwork():
      case ApiTimeout():
      case ApiTls():
        _hostError = failure.message;
      case ApiUnauthenticated():
        _formError = badCredentials ?? failure.message;
      default:
        _formError = failure.message;
    }
  }

  Future<void> _signInWithKeycloak(KeycloakMethod method) async {
    setState(() {
      _clearMessages();
      _busy = method == KeycloakMethod.microsoft
          ? _Busy.microsoft
          : _Busy.coagroId;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .signInWithKeycloak(rawHost: _host.text, method: method);
      if (mounted) widget.onSignedIn?.call();
    } on SignInCancelled {
      if (mounted) {
        setState(() => _formNotice = AppL10n.of(context).signInCancelled);
      }
    } on KeycloakFailure catch (failure) {
      if (mounted) setState(() => _formError = failure.message);
    } on ApiFailure catch (failure) {
      if (mounted) setState(() => _applyFailure(failure));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _signInAsAdmin() async {
    final l10n = AppL10n.of(context);
    setState(() {
      _clearMessages();
      _busy = _Busy.admin;
    });

    try {
      await ref
          .read(sessionProvider.notifier)
          .signIn(
            rawHost: _host.text,
            username: _username.text,
            password: _password.text,
          );
      if (mounted) widget.onSignedIn?.call();
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        // A locked account and a rate limit are both 429, and say so in
        // their own message; a wrong password must not read as either.
        switch (failure) {
          case ApiValidation(:final fieldErrors):
            _usernameError = fieldErrors['username']?.first;
            _passwordError = fieldErrors['password']?.first;
            if (_usernameError == null && _passwordError == null) {
              _formError = failure.message;
            }
          default:
            _applyFailure(failure, badCredentials: l10n.signInBadCredentials);
        }
      });
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// The server field is tucked behind the footer -- it is prefilled, and
  /// most people never change it. It opens by itself whenever there is
  /// something about the server to say, and always on the emergency entry,
  /// whose users are the ones who look after the server.
  bool _editingServer = false;

  bool get _showServer =>
      _editingServer ||
      _hostError != null ||
      _isCleartext ||
      _view == _View.admin;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Back from WhatsApp or the emergency entry returns to the ways in,
      // rather than leaving the app.
      canPop: _view == _View.methods,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _show(_View.methods);
      },
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.x28 - 2,
                    AppSpace.x28,
                    AppSpace.x28 - 2,
                    AppSpace.x28,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: AppSpace.x12),
                      const CoagroLockup(width: 132),
                      const SizedBox(height: 40),
                      ..._body(context),
                      const SizedBox(height: AppSpace.x28),
                      _serverFooter(context),
                    ],
                  ),
                ),
              ),
              const ProductFooter(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final l10n = AppL10n.of(context);
    final messages = [
      if (_formError != null) ...[
        SignInBanner(message: _formError!),
        const SizedBox(height: AppSpace.x14),
      ],
      if (_formNotice != null) ...[
        SignInBanner(message: _formNotice!, tone: SignInBannerTone.info),
        const SizedBox(height: AppSpace.x14),
      ],
    ];

    switch (_view) {
      case _View.methods:
        final busy = _busy != null;
        return [
          SignInTitle(title: l10n.signInHeadline, subtitle: l10n.signInSubcopy),
          const SizedBox(height: AppSpace.x28),
          ...messages,
          ..._serverField(context),
          AppButton(
            label: _busy == _Busy.coagroId
                ? l10n.signInBusy
                : l10n.signInWithCoagroId,
            tone: AppButtonTone.ink,
            onPressed: busy
                ? null
                : () => _signInWithKeycloak(KeycloakMethod.coagroId),
          ),
          const SizedBox(height: AppSpace.x12),
          AppButton(
            label: _busy == _Busy.microsoft
                ? l10n.signInBusy
                : l10n.signInWithMicrosoft,
            tone: AppButtonTone.quiet,
            onPressed: busy
                ? null
                : () => _signInWithKeycloak(KeycloakMethod.microsoft),
          ),
          const SizedBox(height: AppSpace.x12),
          AppButton(
            label: l10n.signInWithWhatsApp,
            tone: AppButtonTone.quiet,
            onPressed: busy ? null : () => _show(_View.whatsapp),
          ),
          const SizedBox(height: AppSpace.x28),
          Text(
            l10n.signInHelp,
            style: AppText.body.copyWith(fontSize: 13.5, color: AppColors.ink3),
          ),
          const SizedBox(height: AppSpace.x12),
          SignInLink(
            label: l10n.signInAdminLink,
            onTap: busy ? null : () => _show(_View.admin),
          ),
        ];

      case _View.whatsapp:
        return [
          SignInBackLink(onTap: () => _show(_View.methods)),
          const SizedBox(height: AppSpace.x12),
          ...messages,
          ..._serverField(context),
          WhatsAppSignIn(
            rawHost: () => _host.text,
            onSignedIn: () => widget.onSignedIn?.call(),
            onServerFailure: (failure) =>
                setState(() => _applyFailure(failure)),
            onMessagesCleared: () => setState(_clearMessages),
          ),
        ];

      case _View.admin:
        final busy = _busy == _Busy.admin;
        return [
          SignInBackLink(onTap: busy ? null : () => _show(_View.methods)),
          const SizedBox(height: AppSpace.x12),
          SignInTitle(
            title: l10n.signInAdminTitle,
            subtitle: l10n.signInAdminSubcopy,
          ),
          const SizedBox(height: AppSpace.x28),
          ...messages,
          ..._serverField(context),
          AppInsetField(
            label: l10n.signInUsernameLabel,
            controller: _username,
            errorText: _usernameError,
            autofillHints: const [AutofillHints.username],
          ),
          const SizedBox(height: AppSpace.x12),
          AppInsetField(
            label: l10n.signInPasswordLabel,
            controller: _password,
            obscureText: true,
            errorText: _passwordError,
            autofillHints: const [AutofillHints.password],
          ),
          const SizedBox(height: AppSpace.x20),
          AppButton(
            label: busy ? l10n.signInBusy : l10n.signInAction,
            tone: AppButtonTone.ink,
            onPressed: busy ? null : _signInAsAdmin,
          ),
        ];
    }
  }

  List<Widget> _serverField(BuildContext context) {
    if (!_showServer) return const [];
    final l10n = AppL10n.of(context);
    return [
      AppInsetField(
        label: l10n.signInServerLabel,
        controller: _host,
        keyboardType: TextInputType.url,
        hintText: l10n.signInServerHint,
        errorText: _hostError,
      ),
      if (_isCleartext) ...[
        const SizedBox(height: AppSpace.x8),
        CleartextWarning(message: l10n.signInCleartextWarning),
      ],
      const SizedBox(height: AppSpace.x20),
    ];
  }

  Widget _serverFooter(BuildContext context) {
    final l10n = AppL10n.of(context);
    final hostLabel = Uri.tryParse(normaliseHost(_host.text).host)?.host;
    return Center(
      child: Semantics(
        button: true,
        label: l10n.signInServerSemantics(hostLabel ?? l10n.signInServerNotSet),
        excludeSemantics: true,
        child: Pressable(
          onTap: () => setState(() => _editingServer = !_editingServer),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kMinHitTarget),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: _isCleartext ? AppColors.warning : AppColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpace.x8),
                Flexible(
                  child: Text(
                    '${hostLabel ?? l10n.signInFooter} · '
                    '${l10n.signInServerChange}',
                    overflow: TextOverflow.ellipsis,
                    style: AppText.mono.copyWith(
                      fontSize: 11.5,
                      color: AppColors.ink3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
