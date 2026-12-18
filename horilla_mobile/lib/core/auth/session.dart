/// Session state, and the providers that hang off it.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_api.dart';
import '../../features/auth/data/auth_models.dart';
import '../../features/auth/data/keycloak_auth.dart';
import '../../l10n/l10n.dart';
import '../api/api_client.dart';
import '../api/api_failure.dart';
import '../api/host.dart';
import '../api/server_mode.dart';
import 'last_host_store.dart';
import 'profile_store.dart';
import 'reset_user_data.dart';
import 'token_store.dart';

/// Who is signed in, if anyone.
@immutable
class Session {
  const Session({
    required this.host,
    required this.user,
    required this.capabilities,
    required this.isCleartext,
    required this.geoFencingEnabled,
    required this.faceDetectionEnabled,
    this.mode = ServerMode.full,
  });

  final String host;
  final SignedInUser user;
  final Capabilities capabilities;

  /// Surfaced in the UI so an unencrypted connection is never invisible.
  final bool isCleartext;

  final bool geoFencingEnabled;
  final bool faceDetectionEnabled;

  /// Which API the server speaks. Read by the few data-layer classes whose
  /// behaviour differs; screens never branch on it.
  final ServerMode mode;
}

final tokenStoreProvider = Provider<TokenStore>((ref) => TokenStore());

final profileStoreProvider = Provider<ProfileStore>((ref) => ProfileStore());

final lastHostStoreProvider = Provider<LastHostStore>((ref) => LastHostStore());

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    tokenStore: ref.watch(tokenStoreProvider),
    onSessionLost: () => ref.read(sessionProvider.notifier).signOut(),
  );
});

final authApiProvider = Provider<AuthApi>(
  (ref) => AuthApi(ref.watch(apiClientProvider)),
);

/// Keycloak's side of a CoagroID / Microsoft sign-in. A provider so tests
/// can stand in for the system browser.
final keycloakAuthProvider = Provider<KeycloakAuthenticator>(
  (ref) => AppAuthKeycloakAuthenticator(),
);

/// A server that answered `/health/` as one the app can talk to.
@immutable
class ServerTarget {
  const ServerTarget({
    required this.host,
    required this.mode,
    required this.isCleartext,
  });

  final String host;
  final ServerMode mode;
  final bool isCleartext;
}

/// A WhatsApp code on its way to someone: where to send it back, and what
/// was typed to ask for it (asking again sends a new code).
@immutable
class PendingWhatsAppSignIn {
  const PendingWhatsAppSignIn({
    required this.target,
    required this.login,
    required this.challenge,
  });

  final ServerTarget target;
  final String login;
  final WhatsAppChallenge challenge;
}

final sessionProvider = NotifierProvider<SessionController, Session?>(
  SessionController.new,
);

class SessionController extends Notifier<Session?> {
  @override
  Session? build() => null;

  /// Signs in with the local username and password -- the emergency entry
  /// for the instance's administrators -- and only then persists anything.
  ///
  /// Order matters: probe the host, then authenticate, then store. A failure
  /// at any step leaves nothing behind, so a half-finished sign-in cannot
  /// strand a token belonging to a server the user never reached.
  Future<void> signIn({
    required String rawHost,
    required String username,
    required String password,
  }) async {
    final target = await _reach(rawHost);
    final result = await ref
        .read(authApiProvider)
        .signIn(
          host: target.host,
          mode: target.mode,
          username: username,
          password: password,
        );
    await _establish(target, result);
  }

  /// Signs in through Keycloak: CoagroID on Keycloak's own page, or
  /// Microsoft through its identity provider.
  ///
  /// The server is checked before the browser opens, so a wrong address is
  /// said up front rather than after the person has typed a password.
  Future<void> signInWithKeycloak({
    required String rawHost,
    required KeycloakMethod method,
  }) async {
    final target = await _reach(rawHost);
    if (target.mode != ServerMode.full) {
      throw ApiIncompatibleServer(l10n.signInSsoNeedsCoagroServer);
    }
    final keycloak = ref.read(keycloakAuthProvider);
    final tokens = await keycloak.signIn(method);
    try {
      final result = await ref
          .read(authApiProvider)
          .keycloakSignIn(
            host: target.host,
            mode: target.mode,
            idToken: tokens.idToken,
          );
      await _establish(
        target,
        result,
        keycloakRefreshToken: tokens.refreshToken,
      );
    } catch (_) {
      // Coagro RH refused (no linked account, say): no Keycloak session is
      // left open behind a sign-in that did not happen.
      unawaited(keycloak.endSession(tokens.refreshToken));
      rethrow;
    }
  }

  /// Sends a sign-in code to the WhatsApp of whoever [login] (a CPF or a
  /// WhatsApp number) belongs to. Nothing is stored until the code is typed.
  Future<PendingWhatsAppSignIn> requestWhatsAppCode({
    required String rawHost,
    required String login,
  }) async {
    final target = await _reach(rawHost);
    final challenge = await ref
        .read(authApiProvider)
        .requestWhatsAppCode(
          host: target.host,
          mode: target.mode,
          login: login,
        );
    return PendingWhatsAppSignIn(
      target: target,
      login: login,
      challenge: challenge,
    );
  }

  /// A new code for the same person; the previous one stops working.
  Future<PendingWhatsAppSignIn> resendWhatsAppCode(
    PendingWhatsAppSignIn pending,
  ) async {
    final challenge = await ref
        .read(authApiProvider)
        .requestWhatsAppCode(
          host: pending.target.host,
          mode: pending.target.mode,
          login: pending.login,
        );
    return PendingWhatsAppSignIn(
      target: pending.target,
      login: pending.login,
      challenge: challenge,
    );
  }

  Future<void> verifyWhatsAppCode(
    PendingWhatsAppSignIn pending,
    String code,
  ) async {
    final result = await ref
        .read(authApiProvider)
        .verifyWhatsAppCode(
          host: pending.target.host,
          mode: pending.target.mode,
          ticket: pending.challenge.ticket,
          code: code,
        );
    await _establish(pending.target, result);
  }

  /// Normalises what was typed and asks the server what it is, before any
  /// credential goes anywhere.
  Future<ServerTarget> _reach(String rawHost) async {
    final normalised = normaliseHost(rawHost);
    if (!normalised.isValid) {
      throw ApiIncompatibleServer(normalised.error!);
    }
    final mode = await ref.read(authApiProvider).probe(normalised.host);
    return ServerTarget(
      host: normalised.host,
      mode: mode,
      isCleartext: normalised.isCleartext,
    );
  }

  /// Turns an accepted sign-in -- whichever way it happened -- into the
  /// session, and only then persists anything.
  Future<void> _establish(
    ServerTarget target,
    SignInResult result, {
    String keycloakRefreshToken = '',
  }) async {
    final host = target.host;
    final mode = target.mode;
    final api = ref.read(authApiProvider);

    // Each mode has its own bar, checked before anything is stored, so a
    // rejection leaves no half-session behind.
    var capabilities = result.capabilities;
    switch (mode) {
      case ServerMode.full:
        // The server claimed the mobile API on /health/; a login that does
        // not deliver it means something between the two is wrong.
        if (!result.hasMobileApi) {
          throw ApiIncompatibleServer(l10n.apiMissingMobileApi);
        }
      case ServerMode.compat:
        await api.checkCompatMinimum(host, result.accessToken);
        // No manifest on these servers: work it out from their checks.
        capabilities = await api.compatCapabilities(host, result.accessToken);
    }

    await ref
        .read(tokenStoreProvider)
        .write(
          StoredSession(
            host: host,
            accessToken: result.accessToken,
            refreshToken: result.refreshToken,
            mode: mode,
            keycloakRefreshToken: keycloakRefreshToken,
          ),
        );

    final profile = StoredProfile(
      user: result.user,
      capabilities: capabilities,
      isCleartext: target.isCleartext,
      geoFencingEnabled: result.geoFencingEnabled,
      faceDetectionEnabled: result.faceDetectionEnabled,
    );
    await ref.read(profileStoreProvider).write(profile);

    // Remembered beyond sign-out, so the sign-in screen opens on this server.
    await ref.read(lastHostStoreProvider).write(host);

    ref.read(apiClientProvider).useServer(host, mode);
    // Nothing the previous person fetched may be shown to this one. No screen
    // is listening yet, so the data is fetched again when Home opens.
    resetUserData(ref);
    state = _sessionFrom(host, profile, mode);
  }

  /// Restores a session from storage at launch.
  ///
  /// Reads only, no network: a returning user gets their app immediately and
  /// can open it with no connection. The token is what proves the session is
  /// real -- if it has expired or been revoked, the first request refreshes
  /// it or signs out, which is the interceptor's job rather than this one's.
  ///
  /// The host is taken from the *token* record, never from the profile, so a
  /// token can only ever be sent back to the server that issued it.
  Future<void> restore() async {
    final stored = await ref.read(tokenStoreProvider).read();
    if (stored == null) {
      state = null;
      return;
    }

    ref.read(apiClientProvider).useServer(stored.host, stored.mode);

    final profile = await ref.read(profileStoreProvider).read();
    if (profile == null) {
      // Token without a profile: still signed in, just nothing cached to
      // draw. Home fetches what it needs anyway.
      state = Session(
        host: stored.host,
        user: const SignedInUser(id: 0, fullName: ''),
        capabilities: Capabilities.empty,
        isCleartext: stored.host.startsWith('http://'),
        geoFencingEnabled: false,
        faceDetectionEnabled: false,
        mode: stored.mode,
      );
      return;
    }

    state = _sessionFrom(stored.host, profile, stored.mode);
  }

  Session _sessionFrom(String host, StoredProfile profile, ServerMode mode) =>
      Session(
        host: host,
        user: profile.user,
        capabilities: profile.capabilities,
        isCleartext: profile.isCleartext,
        geoFencingEnabled: profile.geoFencingEnabled,
        faceDetectionEnabled: profile.faceDetectionEnabled,
        mode: mode,
      );

  /// Follows the server's face-check switch without a new sign-in.
  ///
  /// The login response was the only place the app read it, so turning face
  /// detection on or off reached nobody until they signed in again. Home
  /// carries the current value in its capabilities; null (an older server)
  /// leaves the session as it is.
  Future<void> followFaceDetection(bool? enabled) async {
    final current = state;
    if (enabled == null ||
        current == null ||
        current.faceDetectionEnabled == enabled) {
      return;
    }
    state = Session(
      host: current.host,
      user: current.user,
      capabilities: current.capabilities,
      isCleartext: current.isCleartext,
      geoFencingEnabled: current.geoFencingEnabled,
      faceDetectionEnabled: enabled,
      mode: current.mode,
    );
    final store = ref.read(profileStoreProvider);
    final profile = await store.read();
    if (profile == null) return;
    await store.write(
      StoredProfile(
        user: profile.user,
        capabilities: profile.capabilities,
        isCleartext: profile.isCleartext,
        geoFencingEnabled: profile.geoFencingEnabled,
        faceDetectionEnabled: enabled,
      ),
    );
  }

  /// Ends the session here first, then on the servers.
  ///
  /// The device forgets everything at once, so sign-out works offline and
  /// never waits on the network. Then, best effort: the refresh token is
  /// blacklisted on the Coagro RH server, and the Keycloak session (when the
  /// sign-in went through it) is ended, so neither can be used again.
  Future<void> signOut() async {
    final stored = await ref.read(tokenStoreProvider).read();
    await ref.read(tokenStoreProvider).clear();
    await ref.read(profileStoreProvider).clear();
    // The last server is kept on purpose: the next sign-in starts from it.
    state = null;
    resetUserDataAfterFrame(ref);
    if (stored != null) unawaited(_endRemoteSessions(stored));
  }

  Future<void> _endRemoteSessions(StoredSession stored) async {
    final api = ref.read(authApiProvider);
    final keycloak = ref.read(keycloakAuthProvider);
    await Future.wait([
      if (stored.mode == ServerMode.full && stored.refreshToken.isNotEmpty)
        api.logout(host: stored.host, refreshToken: stored.refreshToken),
      keycloak.endSession(stored.keycloakRefreshToken),
    ]);
  }
}
