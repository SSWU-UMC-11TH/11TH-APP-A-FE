import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../core/session/session_guard.dart';
import '../core/utils/map_bounded.dart';
import '../core/utils/safe_notify.dart';
import '../data/models/favorite_list_item.dart';
import '../data/models/favorite_response_dto.dart';
import '../data/services/favorite_api_service.dart';
import '../data/services/tmdb_movie_service.dart';
import 'load_phase.dart';

/// 내 즐겨찾기 화면(`/my/favorites`)의 상태.
///
/// 1. 세션 확인 → 2. `GET /v8/favorites`(JWT) → 3. movieId로 TMDB 상세를 최대 5개씩 보충
/// → 4. 목록·빈 목록·조회 오류를 결정한다.
/// TMDB 한 건이 실패해도 목록 전체를 비우지 않고 그 카드만 placeholder로 둔다.
///
/// 사용자별 즐겨찾기 상태와 TMDB 공개 영화 정보를 같은 Map에 보관하지 않는다.
/// 이 ViewModel은 Route의 `ValueKey(email:generation)`로 세션마다 새로 만들어진다.
class FavoritesViewModel extends ChangeNotifier with SafeNotify {
  FavoritesViewModel({
    required this.favoriteApi,
    required this.tmdbApi,
    required this.sessionGuard,
    required this.accountId,
    this.onSessionExpired,
    this.enrichmentConcurrency = 5,
  });

  final FavoriteApiService favoriteApi;
  final TmdbMovieService tmdbApi;
  final SessionGuard sessionGuard;
  final String accountId;
  final Future<void> Function()? onSessionExpired;

  /// TMDB 보충 요청을 한 번에 몇 개까지 보낼지. 즐겨찾기가 100개여도 5개씩만 보낸다.
  final int enrichmentConcurrency;

  LoadPhase phase = LoadPhase.idle;
  List<FavoriteListItem> items = const [];
  String? errorMessage;
  int _refreshGeneration = 0;

  bool _isCurrent(int sessionGeneration, int refreshGeneration) =>
      sessionGuard.isCurrent(sessionGeneration, accountId) &&
      refreshGeneration == _refreshGeneration &&
      !isDisposed;

  Future<FavoriteListItem> _enrich(FavoriteResponseDto favorite) async {
    try {
      final movie = await tmdbApi.fetchMovieDetail(favorite.movieId);
      return FavoriteListItem(favorite: favorite, movie: movie);
    } catch (_) {
      return FavoriteListItem(
        favorite: favorite,
        errorMessage: '영화 정보를 불러오지 못했습니다.',
      );
    }
  }

  /// 즐겨찾기 목록을 다시 조회한다. 상세에서 돌아왔을 때도 호출한다.
  ///
  /// 이미 목록이 있으면(재조회) 기존 카드를 유지한 채 바꾸고, 처음이면 로딩을 보여 준다.
  Future<void> refresh() async {
    final sessionGeneration = sessionGuard.generation;
    if (!sessionGuard.isCurrent(sessionGeneration, accountId) || isDisposed) {
      return;
    }
    final refreshGeneration = ++_refreshGeneration;
    if (phase != LoadPhase.ready) phase = LoadPhase.loading;
    errorMessage = null;
    notifyIfAlive();
    try {
      final favorites = await favoriteApi.fetchMyFavorites();
      if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
      final enriched = await mapBounded(
        favorites,
        enrichmentConcurrency,
        _enrich,
      );
      if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
      items = enriched;
      phase = items.isEmpty ? LoadPhase.empty : LoadPhase.ready;
    } catch (error) {
      if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
      if (error is DioException && isSessionExpiredCode(apiErrorCode(error))) {
        await onSessionExpired?.call();
        return;
      }
      // 재조회 실패도 오류 화면으로 보여 준다. 오래된 목록을 최신인 것처럼 두지 않는다.
      items = const [];
      phase = LoadPhase.error;
      errorMessage = '내 즐겨찾기 목록을 불러오지 못했습니다.';
    } finally {
      if (_isCurrent(sessionGeneration, refreshGeneration)) notifyIfAlive();
    }
  }

  /// TMDB 정보를 못 가져온 카드 하나만 다시 조회한다. 다른 카드는 건드리지 않는다.
  Future<void> retryMovie(int movieId) async {
    final sessionGeneration = sessionGuard.generation;
    final refreshGeneration = _refreshGeneration;
    if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
    final index = items.indexWhere((item) => item.movieId == movieId);
    if (index < 0 || items[index].hasMovie || items[index].isRetrying) return;
    final favorite = items[index].favorite;
    _replace(movieId, FavoriteListItem(favorite: favorite, isRetrying: true));
    notifyIfAlive();

    final retried = await _enrich(favorite);
    // 그 사이 목록을 새로 조회했거나 세션이 바뀌었다면 이 결과는 버린다.
    if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
    _replace(movieId, retried);
    notifyIfAlive();
  }

  void _replace(int movieId, FavoriteListItem next) {
    items = [for (final item in items) item.movieId == movieId ? next : item];
  }
}
