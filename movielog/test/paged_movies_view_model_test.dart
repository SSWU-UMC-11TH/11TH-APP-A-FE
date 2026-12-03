import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:movielog/data/models/tmdb_movie_page.dart';
import 'package:movielog/view_models/load_phase.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';

import 'support/fake_tmdb_movie_service.dart';

void main() {
  late FakeTmdbMovieService service;
  late PagedMoviesViewModel vm;

  setUp(() {
    service = FakeTmdbMovieService();
    vm = PagedMoviesViewModel(tmdbApi: service);
  });

  tearDown(() {
    if (!vm.isDisposed) vm.dispose();
  });

  group('영화 목록(Discover) 더 보기', () {
    test('첫 page만 불러오고, 더 보기 성공 시 append 후 nextPage를 올린다', () async {
      await vm.loadInitial();
      expect(vm.phase, LoadPhase.ready);
      expect(vm.movies, hasLength(20));
      expect(vm.nextPage, 2);
      expect(service.discoverCalls, [(page: 1, genreId: null)]);

      await vm.loadNextPage();
      expect(vm.movies, hasLength(40));
      expect(vm.nextPage, 3);
      expect(service.discoverCalls.last, (page: 2, genreId: null));
    });

    test('추가 로딩 중에는 기존 목록을 유지하고 중복 요청을 막는다', () async {
      await vm.loadInitial();
      final gate = Completer<void>();
      service.discoverGate = gate;

      final pending = vm.loadNextPage();
      expect(vm.isLoadingMore, isTrue);
      expect(vm.movies, hasLength(20));
      await vm.loadNextPage(); // 무시된다
      expect(service.discoverCalls.where((c) => c.page == 2), hasLength(1));

      gate.complete();
      await pending;
      expect(vm.isLoadingMore, isFalse);
    });

    test('다음 page 실패 시 목록·nextPage를 유지하고, 재시도는 같은 page를 요청한다', () async {
      await vm.loadInitial();
      service.failDiscoverPages = {2};

      await vm.loadNextPage();
      expect(vm.loadMoreError, isNotNull);
      expect(vm.phase, LoadPhase.ready);
      expect(vm.movies, hasLength(20));
      expect(vm.nextPage, 2);

      service.failDiscoverPages = {};
      await vm.loadNextPage();
      expect(service.discoverCalls.map((c) => c.page), [1, 2, 2]);
      expect(vm.loadMoreError, isNull);
      expect(vm.movies, hasLength(40));
      expect(vm.nextPage, 3);
    });

    test('같은 movieId는 append할 때 제외한다', () async {
      service.discover = (int page, int? genreId) => TmdbMoviePageDto(
        page: page,
        results: [fixtureMovie(1), fixtureMovie(page + 10)],
        totalPages: 3,
        totalResults: 6,
      );
      await vm.loadInitial();
      await vm.loadNextPage();
      expect(vm.movies.map((m) => m.id), [1, 11, 12]);
    });

    test('마지막 page 이후에는 hasMore가 false이고 더 요청하지 않는다', () async {
      service.discover = FakeTmdbMovieService.pagedDiscover(totalPages: 2);
      await vm.loadInitial();
      await vm.loadNextPage();
      expect(vm.hasMore, isFalse);
      await vm.loadNextPage();
      expect(service.discoverCalls, hasLength(2));
    });

    test('total_pages가 500보다 커도 501은 요청하지 않는다', () async {
      service.discover = (int page, int? genreId) => TmdbMoviePageDto(
        page: page,
        results: [fixtureMovie(page)],
        totalPages: 900,
        totalResults: 900,
      );
      await vm.loadInitial();
      expect(vm.totalPages, PagedMoviesViewModel.maxTmdbPage);
      vm.nextPage = 501;
      expect(vm.hasMore, isFalse);
    });

    test('첫 page 실패는 error, 결과가 없으면 empty', () async {
      service.failDiscover = true;
      await vm.loadInitial();
      expect(vm.phase, LoadPhase.error);
      expect(vm.errorMessage, '영화 목록을 불러오지 못했습니다.');

      service.failDiscover = false;
      service.discover = (int page, int? genreId) => const TmdbMoviePageDto(
        page: 1,
        results: [],
        totalPages: 0,
        totalResults: 0,
      );
      await vm.retryInitial();
      expect(vm.phase, LoadPhase.empty);
    });

    test('장르를 바꾸면 목록·page·추가 로딩 상태를 비우고, 이전 장르의 늦은 응답은 무시한다', () async {
      await vm.loadInitial();
      // 다음 page를 요청하는 도중(느린 응답) 장르를 바꾼다.
      final slow = Completer<void>();
      service.discoverGate = slow;
      final staleMore = vm.loadNextPage();
      expect(vm.isLoadingMore, isTrue);

      service.discoverGate = null;
      await vm.selectGenre(28);
      expect(vm.isLoadingMore, isFalse);
      expect(vm.loadMoreError, isNull);
      expect(vm.selectedGenreId, 28);
      expect(vm.movies.first.id, 280001);
      expect(vm.nextPage, 2);

      // 이전 장르(전체)의 page 2 응답이 이제 도착한다.
      slow.complete();
      await staleMore;
      expect(vm.movies, hasLength(20));
      expect(vm.movies.every((m) => m.id > 280000), isTrue);
      expect(vm.nextPage, 2);
    });
  });

  group('검색(Search)', () {
    test('검색어로 page 1부터 요청하고, 결과 없음은 empty', () async {
      await vm.loadInitial(query: '  인셉션 ');
      expect(service.searchCalls.single, (page: 1, query: '인셉션'));
      expect(vm.phase, LoadPhase.ready);
      expect(vm.movies.first.title, '인셉션 결과 1');

      await vm.loadNextPage();
      expect(service.searchCalls.last, (page: 2, query: '인셉션'));
      expect(vm.hasMore, isFalse);

      await vm.loadInitial(query: '없는영화');
      expect(vm.phase, LoadPhase.empty);
      expect(vm.movies, isEmpty);
    });

    test('이전 검색어의 느린 응답이 새 결과를 덮어쓰지 않는다', () async {
      final slow = Completer<void>();
      service.searchGates = {'어': slow};
      final stale = vm.loadInitial(query: '어');
      await vm.loadInitial(query: '어벤져스');
      expect(vm.movies.first.title, '어벤져스 결과 1');

      slow.complete();
      await stale;
      expect(vm.query, '어벤져스');
      expect(vm.movies.first.title, '어벤져스 결과 1');
      expect(vm.movies.any((m) => m.title.startsWith('어 결과')), isFalse);
    });

    test('검색 실패는 검색 전용 문구, 같은 검색어로 다시 시도한다', () async {
      service.failSearch = true;
      await vm.loadInitial(query: '인셉션');
      expect(vm.phase, LoadPhase.error);
      expect(vm.errorMessage, '검색 결과를 불러오지 못했습니다.');

      service.failSearch = false;
      await vm.retryInitial();
      expect(vm.phase, LoadPhase.ready);
      expect(service.searchCalls.last, (page: 1, query: '인셉션'));
    });
  });

  test('화면이 사라진 뒤 도착한 응답은 반영하지 않는다', () async {
    final gate = Completer<void>();
    service.discoverGate = gate;
    final pending = vm.loadInitial();
    vm.dispose();
    gate.complete();
    await pending;
    expect(vm.movies, isEmpty);
  });
}
