import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../data/models/movie_record_models.dart';
import '../data/models/rating_dto.dart';
import '../data/models/rating_request.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/rating_api_service.dart';
import 'auth_view_model.dart';
import 'session_ratings_store.dart';
import 'submit_status.dart';

export 'submit_status.dart';

// 영화 상세에서는 평점 등록만 한다. 수정·삭제는 마이페이지에서 한다.
class MovieDetailViewModel extends ChangeNotifier {
  MovieDetailViewModel(
    this._ratingService,
    this._auth,
    this._sessionRatings,
    this.movie,
  );
  final RatingApiService _ratingService;
  final AuthViewModel _auth;
  final SessionRatingsStore _sessionRatings;
  final TmdbMovieDto movie;

  // Dialog를 닫고 Snackbar로 안내할 오류. 그 외(입력 오류·네트워크)는 Dialog 안에 보여준다.
  static const _closeDialogCodes = {
    'RATING409_1',
    'FAVORITE409_1',
    'MEMBER404_1',
  };

  SubmitStatus submitStatus = SubmitStatus.idle;
  String? submitMessage;
  bool closeDialogOnError = false;
  bool _disposed = false;

  // 이미 즐겨찾기한 영화는 평점만(POST /v8/ratings), 아니면 movie-records로 한 번에 저장한다.
  Future<void> saveRecord({
    required int score,
    String? comment,
    required bool alreadyFavorite,
    required bool addToFavorites,
  }) {
    if (alreadyFavorite) {
      return _submit(
        () => _ratingService.createRating(
          CreateRatingRequest(
            movieId: movie.id,
            score: score,
            comment: comment,
          ),
        ),
      );
    }
    return _submit(() async {
      final record = await _ratingService.createMovieRecord(
        MovieRecordRequest(
          movieId: movie.id,
          score: score,
          comment: comment,
          addToFavorites: addToFavorites,
        ),
      );
      return record.rating;
    });
  }

  Future<void> _submit(Future<RatingDto> Function() request) async {
    if (submitStatus == SubmitStatus.submitting) return;
    final version = _auth.sessionVersion;
    submitStatus = SubmitStatus.submitting;
    submitMessage = null;
    closeDialogOnError = false;
    notifyListeners();

    try {
      // body에는 memberId 없이 TMDB 영화 id만 담고, 사용자는 토큰으로 식별된다.
      final created = await request();
      // 로그아웃·계정 전환 뒤 늦게 온 응답은 새 세션에 섞지 않는다.
      if (version == _auth.sessionVersion) {
        _sessionRatings.upsert(version, created);
      }
      if (_disposed) return;
      submitStatus = SubmitStatus.success;
    } on DioException catch (error) {
      if (isSessionExpiredError(error)) {
        await _auth.expireSession(version: version);
      }
      if (_disposed) return;
      submitStatus = SubmitStatus.error;
      submitMessage = writeErrorMessage(error);
      closeDialogOnError = _closeDialogCodes.contains(apiErrorCode(error));
    } on StateError catch (error) {
      if (_disposed) return;
      submitStatus = SubmitStatus.error;
      submitMessage = error.message;
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
