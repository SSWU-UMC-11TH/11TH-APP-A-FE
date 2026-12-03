import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../core/session/session_guard.dart';
import '../core/utils/safe_notify.dart';
import '../data/services/favorite_api_service.dart';

/// 영화 상세의 즐겨찾기 버튼 상태.
///
/// - [isLoading]: 첫 여부 조회 중
/// - [isSaving]: 등록·해제 요청 중(버튼 비활성)
/// - [isFavorite]: 서버에서 확인한 값. 결과를 기다리지 않고 먼저 바꾸지 않는다(optimistic update 없음)
/// - [errorMessage]: 실패 안내. 실패하면 이전 아이콘 상태를 유지한다.
///
/// 상세 Route가 `ValueKey(email:generation)`으로 만들기 때문에 이 ViewModel은
/// 한 세션 동안만 산다. 응답을 반영하기 전에는 늘 같은 세션인지([SessionGuard])와
/// 화면이 살아 있는지([isDisposed])를 확인한다.
class FavoriteDetailViewModel extends ChangeNotifier with SafeNotify {
  FavoriteDetailViewModel({
    required this.movieId,
    required this.favoriteApi,
    required this.sessionGuard,
    required this.accountId,
    this.onSessionExpired,
  });

  /// TMDB 영화 ID. 즐겨찾기 경로에는 favoriteId가 아니라 이 값을 쓴다.
  final int movieId;
  final FavoriteApiService favoriteApi;
  final SessionGuard sessionGuard;
  final String accountId;

  /// AUTH401_2/3/4일 때 부른다. 8주차 AuthViewModel.expireSession(version:)이 연결된다.
  final Future<void> Function()? onSessionExpired;

  bool isFavorite = false;
  bool hasLoadedStatus = false;
  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;

  bool _isCurrent(int generation) =>
      sessionGuard.isCurrent(generation, accountId) && !isDisposed;

  /// 세션 확인 결과를 record 하나로 돌려준다.
  ({int generation, bool ok}) _snapshot() {
    final generation = sessionGuard.generation;
    return (generation: generation, ok: _isCurrent(generation));
  }

  /// 만료 code면 현재 세션을 한 번 정리하고 true를 돌려준다.
  Future<bool> _handleExpired(Object error) async {
    if (error is! DioException) return false;
    if (!isSessionExpiredCode(apiErrorCode(error))) return false;
    await onSessionExpired?.call();
    return true;
  }

  /// 서버의 현재 여부를 조회한다. 화면 초기화 때 한 번, 실패 후 새로고침 때 호출한다.
  Future<void> load() async {
    if (isLoading || isSaving) return;
    final snap = _snapshot();
    if (!snap.ok) return;
    isLoading = true;
    errorMessage = null;
    notifyIfAlive();
    try {
      final result = await favoriteApi.checkFavorite(movieId: movieId);
      if (!_isCurrent(snap.generation)) return;
      isFavorite = result.isFavorite;
      hasLoadedStatus = true;
    } catch (error) {
      if (!_isCurrent(snap.generation)) return;
      if (await _handleExpired(error)) return;
      errorMessage = '즐겨찾기 여부를 확인하지 못했습니다.';
    } finally {
      if (_isCurrent(snap.generation)) {
        isLoading = false;
        notifyIfAlive();
      }
    }
  }

  /// 서버 성공을 확인한 뒤에만 북마크를 바꾼다. 요청 중에는 중복 탭을 막는다.
  ///
  /// timeout 등으로 응답을 못 받아도 같은 POST를 자동으로 다시 보내지 않는다.
  Future<void> toggle() async {
    if (isSaving || isLoading || !hasLoadedStatus) return;
    final snap = _snapshot();
    if (!snap.ok) return;
    final before = isFavorite;
    isSaving = true;
    errorMessage = null;
    notifyIfAlive();
    try {
      if (before) {
        await favoriteApi.deleteFavorite(movieId: movieId);
      } else {
        await favoriteApi.addFavorite(movieId: movieId);
      }
      if (!_isCurrent(snap.generation)) return;
      isFavorite = !before;
    } catch (error) {
      if (!_isCurrent(snap.generation)) return;
      if (await _handleExpired(error)) return;
      final code = error is DioException ? apiErrorCode(error) : null;
      // 이미 등록(409)·이미 해제(404)면 POST/DELETE를 반복하지 않고 서버의 현재 여부로 맞춘다.
      if (code == 'FAVORITE409_1' || code == 'FAVORITE404_1') {
        await _syncAfterConflict(snap.generation, before);
      } else {
        isFavorite = before;
        errorMessage = before ? '즐겨찾기 해제에 실패했습니다.' : '즐겨찾기 등록에 실패했습니다.';
      }
    } finally {
      if (_isCurrent(snap.generation)) {
        isSaving = false;
        notifyIfAlive();
      }
    }
  }

  Future<void> _syncAfterConflict(int generation, bool before) async {
    try {
      final synced = await favoriteApi.checkFavorite(movieId: movieId);
      if (!_isCurrent(generation)) return;
      isFavorite = synced.isFavorite;
      errorMessage = null;
    } catch (error) {
      if (!_isCurrent(generation)) return;
      if (await _handleExpired(error)) return;
      isFavorite = before;
      errorMessage = '서버 상태를 다시 확인하지 못했습니다.';
    }
  }

  /// 평점·즐겨찾기 통합 저장(Challenge)처럼 다른 경로로 서버 값이 바뀌었을 때 다시 맞춘다.
  Future<void> syncFromServer() => load();
}
