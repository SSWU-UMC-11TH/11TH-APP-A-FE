import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:movielog/core/session/session_guard.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/view_models/favorite_detail_view_model.dart';
import 'package:movielog/view_models/favorites_view_model.dart';
import 'package:movielog/view_models/load_phase.dart';

import 'support/fake_favorite_services.dart';
import 'support/fake_movie_log_services.dart';
import 'support/fake_tmdb_movie_service.dart';

const String accountA = 'a@example.com';
const String tokenA = 'token-a@example.com';

void main() {
  late MemoryTokenStorage storage;
  late FakeFavoriteApiService favoriteApi;
  late SessionGuard guard;
  late int expiredCalls;

  setUp(() {
    storage = MemoryTokenStorage(tokenA);
    favoriteApi = FakeFavoriteApiService(storage);
    guard = SessionGuard()..startSession(accountA);
    expiredCalls = 0;
  });

  group('FavoriteDetailViewModel', () {
    FavoriteDetailViewModel create({int movieId = 550}) =>
        FavoriteDetailViewModel(
          movieId: movieId,
          favoriteApi: favoriteApi,
          sessionGuard: guard,
          accountId: accountA,
          onSessionExpired: () async => expiredCalls++,
        );

    test('load는 movieId로 서버 여부를 조회하고, 조회 전에는 toggle하지 않는다', () async {
      favoriteApi.seed(tokenA, [550]);
      final vm = create();
      await vm.toggle();
      expect(favoriteApi.addCalls, isEmpty);

      await vm.load();
      expect(favoriteApi.checkCalls, [550]);
      expect(vm.hasLoadedStatus, isTrue);
      expect(vm.isFavorite, isTrue);
    });

    test('등록·해제는 서버 성공 뒤에만 아이콘을 바꾸고, 요청 중 중복 탭을 막는다', () async {
      final vm = create();
      await vm.load();
      final gate = Completer<void>();
      favoriteApi.writeGate = gate;

      final adding = vm.toggle();
      expect(vm.isSaving, isTrue);
      expect(vm.isFavorite, isFalse); // optimistic update 없음
      await vm.toggle();
      expect(favoriteApi.addCalls, [550]);

      gate.complete();
      await adding;
      expect(vm.isFavorite, isTrue);
      expect(vm.isSaving, isFalse);

      favoriteApi.writeGate = null;
      await vm.toggle();
      expect(favoriteApi.deleteCalls, [550]);
      expect(vm.isFavorite, isFalse);
      expect(favoriteApi.server[tokenA], isEmpty);
    });

    test('FAVORITE409_1이면 POST를 반복하지 않고 여부 GET으로 맞춘다', () async {
      final vm = create();
      await vm.load(); // false
      favoriteApi.seed(tokenA, [550]); // 다른 기기에서 이미 등록
      await vm.toggle();

      expect(favoriteApi.addCalls, [550]);
      expect(favoriteApi.checkCalls, [550, 550]);
      expect(vm.isFavorite, isTrue);
      expect(vm.errorMessage, isNull);
    });

    test('FAVORITE404_1이면 여부 GET으로 다시 확인한다', () async {
      favoriteApi.seed(tokenA, [550]);
      final vm = create();
      await vm.load(); // true
      favoriteApi.server[tokenA]!.clear(); // 이미 해제됨
      await vm.toggle();

      expect(favoriteApi.deleteCalls, [550]);
      expect(vm.isFavorite, isFalse);
      expect(vm.errorMessage, isNull);
    });

    test('네트워크 실패는 이전 상태를 유지하고 안내하며 로그아웃하지 않는다', () async {
      final vm = create();
      await vm.load();
      favoriteApi.addFailure = (status: 500, code: 'COMMON500', message: '');
      await vm.toggle();
      expect(vm.isFavorite, isFalse);
      expect(vm.errorMessage, '즐겨찾기 등록에 실패했습니다.');
      expect(expiredCalls, 0);

      favoriteApi.addFailure = null;
      favoriteApi.failNetwork = true;
      await vm.toggle();
      expect(vm.isFavorite, isFalse);
      expect(expiredCalls, 0);
    });

    test('첫 여부 조회 실패는 errorMessage, AUTH401_2/3/4는 세션 정리를 한 번 요청한다', () async {
      favoriteApi.failNetwork = true;
      final vm = create();
      await vm.load();
      expect(vm.hasLoadedStatus, isFalse);
      expect(vm.errorMessage, '즐겨찾기 여부를 확인하지 못했습니다.');
      expect(expiredCalls, 0);

      favoriteApi.failNetwork = false;
      favoriteApi.expired = true;
      await vm.load();
      expect(expiredCalls, 1);
    });

    test('응답 전에 로그아웃·계정 전환되면 결과를 반영하지 않는다', () async {
      favoriteApi.seed(tokenA, [550]);
      final vm = create();
      final gate = Completer<void>();
      favoriteApi.checkGate = gate;
      final pending = vm.load();
      guard.invalidate();
      guard.startSession('b@example.com');
      gate.complete();
      await pending;
      expect(vm.hasLoadedStatus, isFalse);
      expect(vm.isFavorite, isFalse);
      expect(vm.isLoading, isTrue); // 이전 세션 ViewModel은 Route Key로 버려진다
    });
  });

  group('FavoritesViewModel', () {
    late FakeTmdbMovieService tmdb;

    setUp(() {
      tmdb = FakeTmdbMovieService()
        ..detailById = {
          for (final id in [550, 680, 13]) id: fixtureMovie(id, title: '영화$id'),
        };
    });

    FavoritesViewModel create() => FavoritesViewModel(
      favoriteApi: favoriteApi,
      tmdbApi: tmdb,
      sessionGuard: guard,
      accountId: accountA,
      onSessionExpired: () async => expiredCalls++,
    );

    test('즐겨찾기 movieId로 TMDB 정보를 합쳐 카드를 만든다', () async {
      favoriteApi.seed(tokenA, [550, 680]);
      final vm = create();
      await vm.refresh();
      expect(vm.phase, LoadPhase.ready);
      expect(vm.items.map((i) => i.movie?.title), ['영화550', '영화680']);
      expect(tmdb.detailCalls, [550, 680]);
    });

    test('빈 목록은 empty, 목록 조회 실패는 error', () async {
      final vm = create();
      await vm.refresh();
      expect(vm.phase, LoadPhase.empty);

      favoriteApi.failNetwork = true;
      await vm.refresh();
      expect(vm.phase, LoadPhase.error);
      expect(vm.errorMessage, '내 즐겨찾기 목록을 불러오지 못했습니다.');
      expect(expiredCalls, 0);
    });

    test('TMDB 한 건 실패는 그 카드만 placeholder, 재조회는 그 카드만 다시 요청한다', () async {
      favoriteApi.seed(tokenA, [550, 680, 13]);
      tmdb.failDetailIds = {680};
      final vm = create();
      await vm.refresh();

      expect(vm.phase, LoadPhase.ready);
      expect(vm.items.where((i) => i.hasMovie), hasLength(2));
      expect(vm.items[1].hasMovie, isFalse);
      expect(vm.items[1].errorMessage, '영화 정보를 불러오지 못했습니다.');

      tmdb.failDetailIds = {};
      tmdb.detailCalls.clear();
      await vm.retryMovie(680);
      expect(tmdb.detailCalls, [680]);
      expect(vm.items.every((i) => i.hasMovie), isTrue);
    });

    test('TMDB 보충 요청은 한 번에 최대 5개만 보낸다', () async {
      final ids = [for (var i = 1; i <= 12; i++) i];
      favoriteApi.seed(tokenA, ids);
      var running = 0;
      var peak = 0;
      final counting = _CountingTmdb(
        onStart: () => peak = ++running > peak ? running : peak,
        onEnd: () => running--,
      );
      final vm = FavoritesViewModel(
        favoriteApi: favoriteApi,
        tmdbApi: counting,
        sessionGuard: guard,
        accountId: accountA,
      );
      await vm.refresh();
      expect(vm.items, hasLength(12));
      expect(peak, 5);
    });

    test('AUTH401 만료는 세션 정리를 요청한다', () async {
      favoriteApi.expired = true;
      final vm = create();
      await vm.refresh();
      expect(expiredCalls, 1);
    });

    test('계정이 바뀐 뒤 도착한 이전 계정의 목록은 반영하지 않는다', () async {
      favoriteApi.seed(tokenA, [550]);
      final vm = create();
      final gate = Completer<void>();
      favoriteApi.listGate = gate;
      final pending = vm.refresh();

      guard.invalidate();
      guard.startSession('b@example.com');
      gate.complete();
      await pending;
      expect(vm.items, isEmpty);
      expect(vm.phase, LoadPhase.loading);

      // 이 ViewModel로 다시 조회해도 다른 세션이라 요청하지 않는다.
      await vm.refresh();
      expect(favoriteApi.listCalls, 1);
    });
  });
}

/// 동시에 몇 개의 TMDB 상세 요청이 진행 중인지 세는 Fake.
class _CountingTmdb extends FakeTmdbMovieService {
  _CountingTmdb({required this.onStart, required this.onEnd});

  final void Function() onStart;
  final void Function() onEnd;

  @override
  Future<TmdbMovieDto> fetchMovieDetail(int movieId) async {
    onStart();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    onEnd();
    return fixtureMovie(movieId);
  }
}
