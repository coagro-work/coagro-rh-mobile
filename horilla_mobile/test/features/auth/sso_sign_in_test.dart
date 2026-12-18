/// Signing in through Keycloak (CoagroID, Microsoft) and with the WhatsApp
/// code, and signing out of all of it.
///
/// Runs the real session path -- probe, exchange, store -- against a fake
/// Coagro RH server, with Keycloak's browser step stood in for: what matters
/// is the order (server first, browser second), what is sent where, and that
/// a refused sign-in leaves nothing stored and no Keycloak session open.
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_mobile/core/api/api_client.dart';
import 'package:horilla_mobile/core/api/api_failure.dart';
import 'package:horilla_mobile/core/auth/session.dart';
import 'package:horilla_mobile/core/auth/token_store.dart';
import 'package:horilla_mobile/features/auth/data/keycloak_auth.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _host = 'https://rh.example.com';

class _MemoryTokenStore implements TokenStore {
  StoredSession? session;
  @override
  Future<StoredSession?> read() async => session;
  @override
  Future<void> write(StoredSession s) async => session = s;
  @override
  Future<void> clear() async => session = null;
}

class _FakeKeycloak implements KeycloakAuthenticator {
  Object? failWith;
  final List<KeycloakMethod> signIns = [];
  final List<String> ended = [];

  @override
  Future<KeycloakTokens> signIn(KeycloakMethod method) async {
    signIns.add(method);
    final failure = failWith;
    if (failure != null) throw failure;
    return const KeycloakTokens(idToken: 'kc-id', refreshToken: 'kc-refresh');
  }

  @override
  Future<void> endSession(String refreshToken) async {
    if (refreshToken.isNotEmpty) ended.add(refreshToken);
  }
}

const _signedIn = {
  'employee': {'id': 7, 'full_name': 'Abigail Roberts'},
  'access': 'rh-access',
  'refresh': 'rh-refresh',
  'capabilities': {
    'role': 'employee',
    'permissions': {'view_payslip': true},
    'features': {'leave': true},
  },
  'face_detection': false,
  'geo_fencing': false,
};

class _CoagroRh implements HttpClientAdapter {
  _CoagroRh({this.compat = false});

  final bool compat;
  int keycloakStatus = 200;
  Map<String, dynamic> keycloakBody = _signedIn;
  int verifyStatus = 200;
  Map<String, dynamic> verifyBody = _signedIn;
  int requestStatus = 200;
  Map<String, dynamic> requestBody = const {
    'ticket': 'signed-ticket',
    'sent_to': '•••• 0001',
    'valid_minutes': 10,
    'resend_wait': 90,
    'notice': null,
  };

  final List<String> hits = [];
  final Map<String, Object?> bodies = {};

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    hits.add(path);
    bodies[path] = options.data;
    if (path == '/health/') {
      return _json(
        200,
        compat
            ? {'status': 'ok'}
            : {'status': 'ok', 'product': 'horilla', 'api': 1},
      );
    }
    switch (path) {
      case '/api/v1/auth/keycloak/':
        return _json(keycloakStatus, keycloakBody);
      case '/api/v1/auth/whatsapp/request/':
        return _json(requestStatus, requestBody);
      case '/api/v1/auth/whatsapp/verify/':
        return _json(verifyStatus, verifyBody);
      case '/api/v1/auth/logout/':
        return _json(200, {});
    }
    return _json(404, {'detail': 'Not found.'});
  }

  ResponseBody _json(int status, Object body) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  // signOut schedules the data reset for after the next frame.
  TestWidgetsFlutterBinding.ensureInitialized();
  late _MemoryTokenStore tokens;
  late _FakeKeycloak keycloak;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    tokens = _MemoryTokenStore();
    keycloak = _FakeKeycloak();
  });

  ProviderContainer build(_CoagroRh server) {
    final client = ApiClient(
      tokenStore: tokens,
      onSessionLost: () {},
      dio: Dio()..httpClientAdapter = server,
    );
    final container = ProviderContainer(
      overrides: [
        tokenStoreProvider.overrideWithValue(tokens),
        apiClientProvider.overrideWithValue(client),
        keycloakAuthProvider.overrideWithValue(keycloak),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<void> keycloakSignIn(
    ProviderContainer c, [
    KeycloakMethod method = KeycloakMethod.coagroId,
  ]) => c
      .read(sessionProvider.notifier)
      .signInWithKeycloak(rawHost: _host, method: method);

  group('Keycloak', () {
    test('CoagroID trades the id_token for the server\'s session', () async {
      final server = _CoagroRh();
      final container = build(server);

      await keycloakSignIn(container);

      expect(keycloak.signIns, [KeycloakMethod.coagroId]);
      expect(server.bodies['/api/v1/auth/keycloak/'], {'id_token': 'kc-id'});
      expect(tokens.session?.accessToken, 'rh-access');
      expect(tokens.session?.refreshToken, 'rh-refresh');
      // Kept only to end the Keycloak session on sign-out.
      expect(tokens.session?.keycloakRefreshToken, 'kc-refresh');
      expect(container.read(sessionProvider)?.user.fullName, 'Abigail Roberts');
    });

    test('Microsoft goes through the same exchange', () async {
      final server = _CoagroRh();
      await keycloakSignIn(build(server), KeycloakMethod.microsoft);

      expect(keycloak.signIns, [KeycloakMethod.microsoft]);
      expect(tokens.session?.accessToken, 'rh-access');
    });

    test(
      'a cancelled sign-in stores nothing and asks the server nothing',
      () async {
        keycloak.failWith = const SignInCancelled();
        final server = _CoagroRh();
        final container = build(server);

        await expectLater(
          keycloakSignIn(container),
          throwsA(isA<SignInCancelled>()),
        );
        expect(server.hits, isNot(contains('/api/v1/auth/keycloak/')));
        expect(tokens.session, isNull);
        expect(container.read(sessionProvider), isNull);
      },
    );

    test('Keycloak unreachable is said as such', () async {
      keycloak.failWith = const KeycloakFailure('sign-in service down');
      await expectLater(
        keycloakSignIn(build(_CoagroRh())),
        throwsA(isA<KeycloakFailure>()),
      );
      expect(tokens.session, isNull);
    });

    test(
      'an account the server cannot find: its words, nothing stored, Keycloak '
      'session ended',
      () async {
        final server = _CoagroRh()
          ..keycloakStatus = 403
          ..keycloakBody = {
            'error': 'Ask HR to check the work e-mail on your record.',
            'code': 'account_not_linked',
          };

        await expectLater(
          keycloakSignIn(build(server)),
          throwsA(
            isA<ApiForbidden>().having(
              (f) => f.message,
              'message',
              contains('work e-mail'),
            ),
          ),
        );
        expect(tokens.session, isNull);
        await Future<void>.delayed(Duration.zero);
        expect(keycloak.ended, ['kc-refresh']);
      },
    );

    test('a server without the endpoint is named, not "not found"', () async {
      final server = _CoagroRh()
        ..keycloakStatus = 404
        ..keycloakBody = {'detail': 'Not found.'};

      await expectLater(
        keycloakSignIn(build(server)),
        throwsA(isA<ApiIncompatibleServer>()),
      );
    });

    test('a compat server is refused before the browser opens', () async {
      await expectLater(
        keycloakSignIn(build(_CoagroRh(compat: true))),
        throwsA(isA<ApiIncompatibleServer>()),
      );
      expect(keycloak.signIns, isEmpty);
    });
  });

  group('WhatsApp code', () {
    test('asks for the code, then signs in with it', () async {
      final server = _CoagroRh();
      final container = build(server);
      final session = container.read(sessionProvider.notifier);

      final pending = await session.requestWhatsAppCode(
        rawHost: _host,
        login: '(62) 99999-0001',
      );
      expect(server.bodies['/api/v1/auth/whatsapp/request/'], {
        'login': '(62) 99999-0001',
      });
      expect(pending.challenge.sentTo, '•••• 0001');
      expect(pending.challenge.resendWait, 90);
      expect(tokens.session, isNull);

      await session.verifyWhatsAppCode(pending, '123456');
      expect(server.bodies['/api/v1/auth/whatsapp/verify/'], {
        'ticket': 'signed-ticket',
        'code': '123456',
      });
      expect(tokens.session?.accessToken, 'rh-access');
      expect(tokens.session?.keycloakRefreshToken, '');
    });

    test('a wrong code carries the server\'s words', () async {
      final server = _CoagroRh()
        ..verifyStatus = 400
        ..verifyBody = {'error': 'Incorrect code.', 'code': 'invalid_code'};
      final session = build(server).read(sessionProvider.notifier);
      final pending = await session.requestWhatsAppCode(
        rawHost: _host,
        login: '529.982.247-25',
      );

      await expectLater(
        session.verifyWhatsAppCode(pending, '000000'),
        throwsA(
          isA<ApiValidation>().having(
            (f) => f.message,
            'message',
            'Incorrect code.',
          ),
        ),
      );
      expect(tokens.session, isNull);
    });

    test('a sign-up awaiting HR is told so', () async {
      final server = _CoagroRh()
        ..requestStatus = 403
        ..requestBody = {
          'error': 'Your sign-up is still awaiting approval by HR.',
          'code': 'pending_approval',
        };

      await expectLater(
        build(server)
            .read(sessionProvider.notifier)
            .requestWhatsAppCode(rawHost: _host, login: '62999990009'),
        throwsA(
          isA<ApiForbidden>().having(
            (f) => f.message,
            'message',
            contains('awaiting approval'),
          ),
        ),
      );
    });
  });

  group('sign-out', () {
    test('ends the session on the server and on Keycloak', () async {
      final server = _CoagroRh();
      final container = build(server);
      await keycloakSignIn(container);

      await container.read(sessionProvider.notifier).signOut();
      // The server and Keycloak calls are fire-and-forget: give them a beat.
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(container.read(sessionProvider), isNull);
      expect(tokens.session, isNull);
      expect(server.bodies['/api/v1/auth/logout/'], {'refresh': 'rh-refresh'});
      expect(keycloak.ended, ['kc-refresh']);
    });
  });

  test('the Keycloak refresh token survives storage', () {
    const stored = StoredSession(
      host: _host,
      accessToken: 'a',
      refreshToken: 'r',
      keycloakRefreshToken: 'kc',
    );
    final back = StoredSession.fromJson(stored.toJson());
    expect(back?.keycloakRefreshToken, 'kc');
    expect(back?.copyWith(accessToken: 'b').keycloakRefreshToken, 'kc');
    // Sessions stored before this field existed still read.
    final old = StoredSession.fromJson({
      'host': _host,
      'access': 'a',
      'refresh': 'r',
    });
    expect(old?.keycloakRefreshToken, '');
  });
}
