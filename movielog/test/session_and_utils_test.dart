import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movielog/core/session/auth_session_bridge.dart';
import 'package:movielog/core/session/session_guard.dart';
import 'package:movielog/core/utils/map_bounded.dart';
import 'package:movielog/core/utils/safe_notify.dart';
import 'package:movielog/view_models/auth_view_model.dart';

import 'support/fake_movie_log_services.dart';

class _Counter extends ChangeNotifier with SafeNotify {
  int notified = 0;

  void bump() {
    notified++;
    notifyIfAlive();
  }
}

void main() {
  group('SessionGuard', () {
    test('새 세션마다 generation이 오르고, 이전 세션 번호는 현재가 아니다', () {
      final guard = SessionGuard();
      final first = guard.startSession('a@example.com');
      expect(guard.isCurrent(first, 'a@example.com'), isTrue);

      guard.invalidate();
      expect(guard.accountId, isNull);
      expect(guard.isCurrent(first, 'a@example.com'), isFalse);

      // 같은 계정으로 다시 로그인해도 새 세션이다.
      final second = guard.startSession('a@example.com');
      expect(second, isNot(first));
      expect(guard.isCurrent(first, 'a@example.com'), isFalse);
      expect(guard.isCurrent(second, 'b@example.com'), isFalse);
    });
  });

  group('AuthSessionBridge', () {
    late MemoryTokenStorage storage;
    late AuthViewModel auth;
    late AuthSessionBridge bridge;

    setUp(() {
      storage = MemoryTokenStorage('token-a@example.com');
      auth = AuthViewModel(
        FakeAuthApiService(
          accounts: {
            'a@example.com': (password: 'Pw1234!a', nickname: '에이'),
            'b@example.com': (password: 'Pw1234!b', nickname: '비'),
          },
        ),
        FakeMemberApiService(
          storage,
          members: {
            'token-a@example.com': fixtureMember(email: 'a@example.com'),
            'token-b@example.com': fixtureMember(email: 'b@example.com'),
          },
        ),
        storage,
      );
      bridge = AuthSessionBridge(
        authSignals: auth,
        sessionVersion: () => auth.sessionVersion,
        verifiedEmail: () =>
            auth.status == AuthStatus.signedIn ? auth.member?.email : null,
      );
    });

    tearDown(() => bridge.dispose());

    test('GET me로 확인한 email이 생길 때 세션을 시작하고, 로그아웃·계정 전환이면 바꾼다', () async {
      expect(bridge.guard.accountId, isNull);
      await auth.restoreSession();
      expect(bridge.guard.accountId, 'a@example.com');
      final aGeneration = bridge.guard.generation;

      await auth.logout();
      expect(bridge.guard.accountId, isNull);
      expect(bridge.guard.isCurrent(aGeneration, 'a@example.com'), isFalse);

      await auth.login('b@example.com', 'Pw1234!b');
      // 로그인 직후에는 아직 GET me 전이라 세션이 없다.
      expect(bridge.guard.accountId, isNull);
      await auth.loadMember();
      expect(bridge.guard.accountId, 'b@example.com');
    });

    test('닉네임 수정은 세션을 바꾸지 않는다', () async {
      await auth.restoreSession();
      final generation = bridge.guard.generation;
      auth.updateMember(
        fixtureMember(email: 'a@example.com', nickname: '새닉네임'),
      );
      expect(bridge.guard.generation, generation);
      expect(bridge.guard.isCurrent(generation, 'a@example.com'), isTrue);
    });
  });

  group('mapBounded', () {
    test('결과 순서를 지키며 동시에 최대 N개만 실행한다', () async {
      var running = 0;
      var peak = 0;
      final result = await mapBounded<int, String>(
        List<int>.generate(12, (i) => i),
        5,
        (int value) async {
          running++;
          peak = running > peak ? running : peak;
          await Future<void>.delayed(Duration(milliseconds: 12 - value));
          running--;
          return '영화 $value';
        },
      );
      expect(peak, 5);
      expect(result, [for (var i = 0; i < 12; i++) '영화 $i']);
    });

    test('빈 입력은 빈 결과, 0 이하 동시성은 오류', () async {
      expect(await mapBounded<int, int>(const [], 0, (v) async => v), isEmpty);
      expect(
        () => mapBounded<int, int>(const [1], 0, (v) async => v),
        throwsArgumentError,
      );
    });
  });

  test('SafeNotify: dispose 뒤에는 알림을 보내지 않는다', () {
    final counter = _Counter();
    var heard = 0;
    counter.addListener(() => heard++);
    counter.bump();
    counter.dispose();
    expect(counter.isDisposed, isTrue);
    expect(() => counter.bump(), returnsNormally);
    expect(heard, 1);
  });
}
