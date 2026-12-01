import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../data/models/rating_with_movie.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/rating_api_service.dart';
import '../data/services/tmdb_movie_service.dart';
import 'auth_view_model.dart';
import 'session_ratings_store.dart';

enum MyRatingsLoadStatus { idle, loading, success, empty }

class MyRatingsViewModel extends ChangeNotifier {
  MyRatingsViewModel(
    this._service,
    this._movieService,
    this._auth,
    this._sessionRatings,
  );
  final RatingApiService _service;
  final TmdbMovieService _movieService;
  final AuthViewModel _auth;
  final SessionRatingsStore _sessionRatings;

  // 같은 movieId는 TMDB에 한 번만 묻는다.
  final Map<int, TmdbMovieDto?> _movieCache = {};
  int _requestVersion = 0;
  bool _disposed = false;

  List<RatingWithMovie> ratings = const [];
  MyRatingsLoadStatus status = MyRatingsLoadStatus.idle;
  String? message;

  // 다중 선택 삭제(Challenge)
  bool isSelecting = false;
  final Set<int> selectedRatingIds = {};
  bool isDeletingSelected = false;

  // 현재 세션에서 등록·수정한 Rating에 TMDB 제목·포스터를 붙인다.
  Future<void> load() async {
    final version = ++_requestVersion;
    final sessionVersion = _auth.sessionVersion;
    if (ratings.isEmpty) status = MyRatingsLoadStatus.loading;
    message = null;
    _notify();

    bool isStale() => _disposed || version != _requestVersion;

    final rawRatings = _sessionRatings.ratingsFor(sessionVersion);
    final entries = <RatingWithMovie>[];
    var missingMovies = 0;
    for (final rating in rawRatings) {
      if (isStale()) return;
      if (!_movieCache.containsKey(rating.movieId)) {
        try {
          _movieCache[rating.movieId] = await _movieService.findMovieById(
            rating.movieId,
          );
        } on DioException {
          // 일시적 실패는 캐시하지 않고, 평점은 placeholder로 남긴다.
        }
      }
      final movie = _movieCache[rating.movieId];
      if (movie == null) missingMovies++;
      entries.add(RatingWithMovie(rating: rating, movie: movie));
    }
    if (isStale()) return;

    ratings = entries;
    final ids = entries.map((entry) => entry.rating.ratingId).toSet();
    selectedRatingIds.retainAll(ids);
    status = entries.isEmpty
        ? MyRatingsLoadStatus.empty
        : MyRatingsLoadStatus.success;
    if (entries.isEmpty) isSelecting = false;
    if (missingMovies > 0) {
      message = '일부 영화 정보를 가져오지 못해 제목·포스터를 대신 표시합니다.';
    }
    _notify();
  }

  // 쓰기 실패는 rethrow해 Dialog가 서버 message를 보여주게 한다.
  Future<void> updateRating({
    required int ratingId,
    required int score,
    String? comment,
  }) async {
    final version = _auth.sessionVersion;
    try {
      final updated = await _service.updateRating(
        ratingId: ratingId,
        score: score,
        comment: comment,
      );
      if (version != _auth.sessionVersion) return;
      _sessionRatings.upsert(version, updated);
    } on DioException catch (error) {
      await _handleWriteError(error, version, ratingId);
      rethrow;
    }
    await load();
  }

  Future<void> deleteRating(int ratingId) async {
    final version = _auth.sessionVersion;
    try {
      await _service.deleteRating(ratingId);
      if (version != _auth.sessionVersion) return;
      _sessionRatings.remove(version, ratingId);
    } on DioException catch (error) {
      await _handleWriteError(error, version, ratingId);
      rethrow;
    }
    await load();
  }

  // 401은 세션 정리, 404는 목록에서 제거, 403은 안내만 하고 로그아웃하지 않는다.
  Future<void> _handleWriteError(
    DioException error,
    int version,
    int ratingId,
  ) async {
    if (isSessionExpiredError(error)) {
      await _auth.expireSession(version: version);
      return;
    }
    if (apiErrorCode(error) == 'RATING404_1' &&
        version == _auth.sessionVersion) {
      _sessionRatings.remove(version, ratingId);
      await load();
    }
  }

  void startSelecting() {
    isSelecting = true;
    selectedRatingIds.clear();
    _notify();
  }

  void cancelSelecting() {
    isSelecting = false;
    selectedRatingIds.clear();
    _notify();
  }

  void toggleSelected(int ratingId) {
    if (!selectedRatingIds.remove(ratingId)) selectedRatingIds.add(ratingId);
    _notify();
  }

  // 실패한 개수를 돌려준다. 실패한 항목은 선택 상태로 남겨 다시 시도할 수 있게 한다.
  Future<int> deleteSelectedRatings() async {
    if (isDeletingSelected || selectedRatingIds.isEmpty) return 0;
    final version = _auth.sessionVersion;
    isDeletingSelected = true;
    _notify();
    var failed = 0;
    try {
      // 순회 중 remove하면 ConcurrentModificationError가 나므로 복사본을 돈다.
      for (final ratingId in selectedRatingIds.toList()) {
        if (version != _auth.sessionVersion) break;
        try {
          await _service.deleteRating(ratingId);
          _sessionRatings.remove(version, ratingId);
          selectedRatingIds.remove(ratingId);
        } on DioException catch (error) {
          if (isSessionExpiredError(error)) {
            await _auth.expireSession(version: version);
            break;
          }
          if (apiErrorCode(error) == 'RATING404_1') {
            // 이미 없는 평점은 지워진 것으로 본다.
            _sessionRatings.remove(version, ratingId);
            selectedRatingIds.remove(ratingId);
          } else {
            failed++;
          }
        }
      }
    } finally {
      isDeletingSelected = false;
      _notify();
    }
    if (selectedRatingIds.isEmpty) isSelecting = false;
    await load();
    return failed;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _requestVersion++;
    super.dispose();
  }
}
