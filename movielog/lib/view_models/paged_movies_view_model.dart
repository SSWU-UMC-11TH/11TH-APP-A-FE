import 'package:flutter/foundation.dart';

import '../core/utils/safe_notify.dart';
import '../data/models/tmdb_genre_dto.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/models/tmdb_movie_page.dart';
import '../data/services/tmdb_movie_service.dart';
import 'load_phase.dart';

/// TMDB Discover·Search를 한 page씩 불러오는 목록 상태(영화 목록·검색 공용).
///
/// 5주차의 "Discover를 여러 번 호출해 최대 30개 수집" 대신, 첫 page만 보여 주고
/// 사용자가 더 보기를 누를 때마다 다음 page를 붙인다.
/// 영화 목록과 검색은 각각 별도 인스턴스를 쓴다.
///
/// - [nextPage]: 다음에 요청할 page. 실패하면 그대로 둬서 같은 page를 다시 요청한다.
/// - [totalPages]: 서버 total_pages와 TMDB 최대 500 중 작은 값
/// - [isLoadingMore]·[loadMoreError]: 기존 목록을 지우지 않고 하단에만 보여 준다.
/// - `_requestGeneration`: 장르·검색어가 바뀌면 올려서, 이전 조건의 늦은 응답을 버린다.
class PagedMoviesViewModel extends ChangeNotifier with SafeNotify {
  PagedMoviesViewModel({required this.tmdbApi});

  final TmdbMovieService tmdbApi;

  static const int maxTmdbPage = 500;

  LoadPhase phase = LoadPhase.idle;
  final List<TmdbMovieDto> movies = [];
  int nextPage = 1;
  int totalPages = 1;
  bool isLoadingMore = false;
  String? errorMessage;
  String? loadMoreError;

  /// 영화 목록 화면의 장르 Chip. 검색 화면에서는 쓰지 않는다.
  List<TmdbGenreDto> genres = const [];

  int _requestGeneration = 0;
  ({int? genreId, String query}) _condition = (genreId: null, query: '');

  bool get hasMore => nextPage <= totalPages;
  int? get selectedGenreId => _condition.genreId;
  String get query => _condition.query;

  /// 장르 Chip 목록. 실패해도 영화 목록은 "전체"로 볼 수 있으므로 오류 화면을 띄우지 않는다.
  Future<void> loadGenres() async {
    try {
      final fetched = await tmdbApi.fetchGenres();
      if (isDisposed) return;
      genres = fetched;
      notifyIfAlive();
    } catch (_) {
      // Chip 없이 "전체"만 보인다. 다음 화면 진입 때 다시 시도한다.
    }
  }

  /// 조건(장르·검색어)을 바꾸거나 새로고침한다. 이전 목록·page·추가 로딩 상태를 모두 비운다.
  Future<void> loadInitial({int? genreId, String query = ''}) async {
    if (isDisposed) return;
    _condition = (genreId: genreId, query: query.trim());
    final generation = ++_requestGeneration;
    final condition = _condition;
    phase = LoadPhase.loading;
    errorMessage = null;
    loadMoreError = null;
    isLoadingMore = false;
    movies.clear();
    nextPage = 1;
    totalPages = 1;
    notifyIfAlive();
    try {
      final page = await _fetchPage(1, condition);
      if (generation != _requestGeneration || isDisposed) return;
      _applyFirstPage(page);
    } catch (_) {
      if (generation != _requestGeneration || isDisposed) return;
      phase = LoadPhase.error;
      errorMessage = condition.query.isEmpty
          ? '영화 목록을 불러오지 못했습니다.'
          : '검색 결과를 불러오지 못했습니다.';
    } finally {
      if (generation == _requestGeneration && !isDisposed) notifyIfAlive();
    }
  }

  /// 장르 Chip 선택. 같은 장르를 다시 눌러도(오류 상태가 아니면) 요청하지 않는다.
  Future<void> selectGenre(int? genreId) async {
    if (genreId == selectedGenreId && phase != LoadPhase.error) return;
    await loadInitial(genreId: genreId);
  }

  /// 첫 page 조회 실패 후 같은 조건으로 다시 요청한다.
  Future<void> retryInitial() =>
      loadInitial(genreId: _condition.genreId, query: _condition.query);

  /// 더 보기. 실패해도 nextPage를 올리지 않아 같은 page를 다시 요청할 수 있다.
  Future<void> loadNextPage() async {
    if (isDisposed || isLoadingMore || !hasMore || phase != LoadPhase.ready) {
      return;
    }
    final generation = _requestGeneration;
    final pageToLoad = nextPage;
    final condition = _condition;
    isLoadingMore = true;
    loadMoreError = null;
    notifyIfAlive();
    try {
      final page = await _fetchPage(pageToLoad, condition);
      if (generation != _requestGeneration || isDisposed) return;
      _appendPage(page);
    } catch (_) {
      if (generation != _requestGeneration || isDisposed) return;
      loadMoreError = '다음 페이지를 불러오지 못했습니다. 같은 페이지를 다시 요청합니다.';
    } finally {
      if (generation == _requestGeneration && !isDisposed) {
        isLoadingMore = false;
        notifyIfAlive();
      }
    }
  }

  Future<TmdbMoviePageDto> _fetchPage(
    int page,
    ({int? genreId, String query}) condition,
  ) async {
    final result = condition.query.isNotEmpty
        ? await tmdbApi.searchMovies(page: page, query: condition.query)
        : await tmdbApi.discoverMovies(page: page, genreId: condition.genreId);
    if (result.page != page || result.page < 1 || result.totalPages < 0) {
      throw const FormatException('TMDB page metadata is inconsistent.');
    }
    return result;
  }

  void _applyFirstPage(TmdbMoviePageDto page) {
    movies
      ..clear()
      ..addAll(_dedupe(page.results));
    _updatePaging(page);
    phase = movies.isEmpty ? LoadPhase.empty : LoadPhase.ready;
  }

  void _appendPage(TmdbMoviePageDto page) {
    movies.addAll(_dedupe(page.results));
    _updatePaging(page);
  }

  /// 성공한 응답을 반영할 때만 page를 올린다. 501 page는 요청하지 않는다.
  void _updatePaging(TmdbMoviePageDto page) {
    totalPages = page.totalPages > maxTmdbPage ? maxTmdbPage : page.totalPages;
    nextPage = page.page + 1;
  }

  /// TMDB는 page가 바뀌어도 같은 영화를 다시 줄 수 있으므로 이미 가진 id는 뺀다.
  List<TmdbMovieDto> _dedupe(List<TmdbMovieDto> incoming) {
    final seen = movies.map((movie) => movie.id).toSet();
    return incoming.where((movie) => seen.add(movie.id)).toList();
  }

  @override
  void dispose() {
    _requestGeneration++;
    super.dispose();
  }
}
