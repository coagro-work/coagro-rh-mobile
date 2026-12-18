/// Sign-in through Keycloak, the identity provider of every Coagro system.
///
/// The app is a public OIDC client: it runs the authorization code flow with
/// PKCE in the system browser (flutter_appauth -- Custom Tabs on Android,
/// ASWebAuthenticationSession on iOS), so the password is only ever typed on
/// Keycloak's own page and no client secret ships in the app. The id_token it
/// gets back is traded at the Coagro RH server (`/auth/keycloak/`) for the
/// server's own tokens; from there on the session is the same as any other.
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_appauth/flutter_appauth.dart';

import '../../../l10n/l10n.dart';

/// The realm every Coagro system signs in to. Overridable per build
/// (`--dart-define=KEYCLOAK_ISSUER=...`) to point at a local Keycloak.
const String kKeycloakIssuer = String.fromEnvironment(
  'KEYCLOAK_ISSUER',
  defaultValue: 'https://auth.coagro.work/realms/coagro',
);

/// The app's own client in that realm: public, PKCE S256, no secret. The
/// server checks every id_token was issued to it (OIDC_MOBILE_CLIENT_ID).
const String kKeycloakClientId = String.fromEnvironment(
  'KEYCLOAK_CLIENT_ID',
  defaultValue: 'coagro-rh-mobile',
);

/// Where Keycloak sends the browser back. The scheme is registered in
/// android/app/build.gradle.kts and ios/Runner/Info.plist.
const String kKeycloakRedirectUrl = 'br.coagro.rh:/oauthredirect';

/// The alias of the Microsoft (Entra ID) identity provider in the realm --
/// the same hint the website's "Sign in with Microsoft" sends.
const String kMicrosoftIdpHint = 'entra';

enum KeycloakMethod {
  /// Keycloak's own login page: CoagroID (or e-mail) and password.
  coagroId,

  /// Straight to Microsoft through the `entra` identity provider.
  microsoft,
}

/// What a finished Keycloak sign-in hands over.
@immutable
class KeycloakTokens {
  const KeycloakTokens({required this.idToken, this.refreshToken = ''});

  /// Traded at the Coagro RH server for its tokens.
  final String idToken;

  /// Kept only to end the Keycloak session on sign-out.
  final String refreshToken;
}

/// The person closed the browser or pressed back: not an error, and not
/// something to show in red.
final class SignInCancelled implements Exception {
  const SignInCancelled();
}

/// Keycloak's side went wrong: unreachable, refused, or not available on
/// this platform. Kept apart from ApiFailure, which is about the Coagro RH
/// server -- the screen must not blame the server address for Keycloak.
final class KeycloakFailure implements Exception {
  const KeycloakFailure(this.message);

  final String message;

  @override
  String toString() => 'KeycloakFailure: $message';
}

abstract class KeycloakAuthenticator {
  Future<KeycloakTokens> signIn(KeycloakMethod method);

  /// Ends the Keycloak session behind [refreshToken]. Best effort: signing
  /// out of the app never waits on, or fails because of, Keycloak.
  Future<void> endSession(String refreshToken);
}

class AppAuthKeycloakAuthenticator implements KeycloakAuthenticator {
  AppAuthKeycloakAuthenticator({FlutterAppAuth? appAuth, Dio? dio})
    : _appAuth = appAuth ?? const FlutterAppAuth(),
      _dio = dio ?? Dio();

  final FlutterAppAuth _appAuth;
  final Dio _dio;

  @override
  Future<KeycloakTokens> signIn(KeycloakMethod method) async {
    // flutter_appauth has no web implementation; the web build is a preview.
    if (kIsWeb) throw KeycloakFailure(l10n.signInSsoNotOnWeb);

    final AuthorizationTokenResponse response;
    try {
      response = await _appAuth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          kKeycloakClientId,
          kKeycloakRedirectUrl,
          issuer: kKeycloakIssuer,
          scopes: const ['openid', 'email', 'profile'],
          // Always ask, as the Hub does: a phone is often shared, and a
          // remembered Keycloak session would sign the next person in as
          // the previous one.
          promptValues: const ['login'],
          additionalParameters: method == KeycloakMethod.microsoft
              ? const {'kc_idp_hint': kMicrosoftIdpHint}
              : null,
        ),
      );
    } on FlutterAppAuthUserCancelledException {
      throw const SignInCancelled();
    } on FlutterAppAuthPlatformException catch (e) {
      throw _failureFrom(e.platformErrorDetails);
    } on PlatformException catch (e) {
      // Older plugin paths still raise a bare PlatformException.
      if (_looksCancelled(e.code) || _looksCancelled(e.message)) {
        throw const SignInCancelled();
      }
      throw KeycloakFailure(l10n.signInKeycloakUnavailable);
    }

    final idToken = response.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw KeycloakFailure(l10n.signInKeycloakFailed);
    }
    return KeycloakTokens(
      idToken: idToken,
      refreshToken: response.refreshToken ?? '',
    );
  }

  KeycloakFailure _failureFrom(FlutterAppAuthPlatformErrorDetails details) {
    final error = details.error;
    if (_looksCancelled(error) || _looksCancelled(details.errorDescription)) {
      throw const SignInCancelled();
    }
    // An OAuth error is Keycloak saying no (access_denied, a disabled
    // account, an identity provider that refused). Anything else is the
    // device not reaching it: discovery, the token call, TLS.
    if (error != null && error.isNotEmpty) {
      return KeycloakFailure(l10n.signInKeycloakFailed);
    }
    return KeycloakFailure(l10n.signInKeycloakUnavailable);
  }

  static bool _looksCancelled(String? text) {
    final value = text?.toLowerCase() ?? '';
    return value.contains('cancel');
  }

  @override
  Future<void> endSession(String refreshToken) async {
    if (refreshToken.isEmpty || kIsWeb) return;
    try {
      // The back-channel logout of a public client: no browser round trip,
      // and the Keycloak SSO cookie the browser holds stops being valid.
      await _dio.post<void>(
        '$kKeycloakIssuer/protocol/openid-connect/logout',
        data: {'client_id': kKeycloakClientId, 'refresh_token': refreshToken},
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          sendTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
        ),
      );
    } catch (_) {
      // Already expired, offline, or Keycloak down: the app session is gone
      // either way, and the next sign-in asks for the password (prompt=login).
    }
  }
}
