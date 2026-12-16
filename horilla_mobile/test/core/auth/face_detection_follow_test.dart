/// The face-check switch follows the server without a new sign-in.
///
/// The login response was the only place it was read, so turning face
/// detection on or off reached nobody until they signed in again. Home now
/// carries it in its capabilities, and the session follows.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_mobile/core/auth/profile_store.dart';
import 'package:horilla_mobile/core/auth/session.dart';
import 'package:horilla_mobile/features/auth/data/auth_models.dart';
import 'package:horilla_mobile/features/home/data/home_api.dart';
import 'package:horilla_mobile/features/home/data/home_models.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _user = SignedInUser(id: 7, fullName: 'First Person');

class _SignedIn extends SessionController {
  @override
  Session? build() => const Session(
    host: 'https://hr.example.test',
    user: _user,
    capabilities: Capabilities.empty,
    isCleartext: false,
    geoFencingEnabled: false,
    faceDetectionEnabled: false,
  );
}

class _Home implements HomeApi {
  _Home(this.capabilities);

  final Map<String, dynamic> capabilities;

  @override
  Future<HomeData> fetch() async => HomeData.fromJson({
    'employee': {'id': 7, 'full_name': 'First Person'},
    'capabilities': capabilities,
  });
}

ProviderContainer _container(Map<String, dynamic> capabilities) {
  final container = ProviderContainer(
    overrides: [
      sessionProvider.overrideWith(_SignedIn.new),
      homeApiProvider.overrideWithValue(_Home(capabilities)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test(
    'switched on at the server, home turns it on and remembers it',
    () async {
      await ProfileStore().write(
        const StoredProfile(
          user: _user,
          capabilities: Capabilities.empty,
          isCleartext: false,
          geoFencingEnabled: false,
          faceDetectionEnabled: false,
        ),
      );
      final container = _container({
        'role': 'employee',
        'face_detection': true,
      });

      await container.read(homeProvider.future);

      expect(container.read(sessionProvider)!.faceDetectionEnabled, isTrue);
      expect((await ProfileStore().read())!.faceDetectionEnabled, isTrue);
    },
  );

  test('a server that does not send it leaves the session alone', () async {
    final container = _container({'role': 'employee'});

    await container.read(homeProvider.future);

    expect(container.read(sessionProvider)!.faceDetectionEnabled, isFalse);
  });
}
