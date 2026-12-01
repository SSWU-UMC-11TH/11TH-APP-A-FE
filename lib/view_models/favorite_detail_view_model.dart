import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../core/session/session_guard.dart';
import '../core/utils/safe_notify.dart';
import '../data/services/favorite_api_service.dart';
import 'auth_view_model.dart';

// 영화 상세의 즐겨찾기 버튼 상태. 서버 성공을 확인한 뒤에만 북마크를 바꾼다.
class FavoriteDetailViewModel extends ChangeNotifier with SafeNotify {
  FavoriteDetailViewModel({
    required this.movieId,
    required this.favoriteApi,
    required this.sessionGuard,
    required this.accountId,
    required this.auth,
  });

  // 즐겨찾기 경로에는 favoriteId가 아니라 이 TMDB movieId를 쓴다.
  final int movieId;
  final FavoriteApiService favoriteApi;
  final SessionGuard sessionGuard;
  final String accountId;
  final AuthViewModel auth;

  bool isFavorite = false;
  bool hasLoadedStatus = false;
  // 첫 여부 조회 중
  bool isLoading = false;
  // 등록·해제 중
  bool isSaving = false;
  String? errorMessage;

  ({int generation, bool ok}) _snapshot() {
    final generation = sessionGuard.generation;
    return (
      generation: generation,
      ok: sessionGuard.isCurrent(generation, accountId) && !isDisposed,
    );
  }

  bool _isStale(int generation) =>
      !sessionGuard.isCurrent(generation, accountId) || isDisposed;

  Future<void> load() async {
    if (isLoading || isSaving) return;
    final snap = _snapshot();
    if (!snap.ok) return;
    final authVersion = auth.sessionVersion;
    isLoading = true;
    errorMessage = null;
    notifyIfAlive();

    try {
      final result = await favoriteApi.checkFavorite(movieId: movieId);
      if (_isStale(snap.generation)) return;
      isFavorite = result.isFavorite;
      hasLoadedStatus = true;
    } catch (error) {
      if (_isStale(snap.generation)) return;
      await _expireIfNeeded(error, authVersion);
      errorMessage = '즐겨찾기 여부를 확인하지 못했습니다.';
    } finally {
      if (!_isStale(snap.generation)) {
        isLoading = false;
        notifyIfAlive();
      }
    }
  }

  // 요청 중에는 중복 탭을 막고, 결과를 기다리지 않고 먼저 바꾸지 않는다(optimistic 아님).
  Future<void> toggle() async {
    if (isSaving || isLoading || !hasLoadedStatus) return;
    final snap = _snapshot();
    if (!snap.ok) return;
    final authVersion = auth.sessionVersion;
    final before = isFavorite;
    isSaving = true;
    errorMessage = null;
    notifyIfAlive();

    try {
      if (before) {
        await favoriteApi.deleteFavorite(movieId: movieId);
      } else {
        // timeout이어도 같은 POST를 자동으로 다시 보내지 않는다.
        await favoriteApi.addFavorite(movieId: movieId);
      }
      if (_isStale(snap.generation)) return;
      isFavorite = !before;
    } on DioException catch (error) {
      if (_isStale(snap.generation)) return;
      final code = apiErrorCode(error);
      // 이미 등록(409)·이미 해제(404)면 서버의 현재 여부로 화면을 맞춘다.
      if (code == 'FAVORITE409_1' || code == 'FAVORITE404_1') {
        await _syncFromServer(snap.generation, before);
      } else {
        await _expireIfNeeded(error, authVersion);
        isFavorite = before;
        errorMessage = _failMessage(before);
      }
    } catch (_) {
      if (_isStale(snap.generation)) return;
      isFavorite = before;
      errorMessage = _failMessage(before);
    } finally {
      if (!_isStale(snap.generation)) {
        isSaving = false;
        notifyIfAlive();
      }
    }
  }

  Future<void> _syncFromServer(int generation, bool before) async {
    try {
      final synced = await favoriteApi.checkFavorite(movieId: movieId);
      if (_isStale(generation)) return;
      isFavorite = synced.isFavorite;
      errorMessage = null;
    } catch (_) {
      if (_isStale(generation)) return;
      isFavorite = before;
      errorMessage = '서버 상태를 다시 확인하지 못했습니다.';
    }
  }

  // AUTH401_2/3/4만 세션을 정리한다. 403·네트워크 실패로는 로그아웃하지 않는다.
  Future<void> _expireIfNeeded(Object error, int authVersion) async {
    if (error is DioException && isSessionExpiredError(error)) {
      await auth.expireSession(version: authVersion);
    }
  }

  String _failMessage(bool before) =>
      before ? '즐겨찾기 해제에 실패했습니다.' : '즐겨찾기 등록에 실패했습니다.';
}
