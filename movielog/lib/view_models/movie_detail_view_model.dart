import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../data/models/movie_record_models.dart';
import '../data/models/rating_dto.dart';
import '../data/models/rating_request.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/movie_record_api_service.dart';
import '../data/services/rating_api_service.dart';
import 'auth_view_model.dart';
import 'session_ratings_store.dart';
import 'submit_status.dart';

export 'submit_status.dart';

/// 영화 상세 화면의 상태. 이 화면은 평점 "등록"만 한다.
///
/// v8 등록은 `POST /v8/ratings`에 토큰만으로 보내고, path·body에 memberId가 없다.
/// 등록 response의 Rating 객체를 [SessionRatingsStore]에 넣어
/// 마이페이지의 "이번 세션에 등록한 평점"에서 바로 수정·삭제할 수 있게 한다.
///
/// 9주차 Challenge: 아직 즐겨찾기하지 않은 영화는 `POST /v8/movie-records`로
/// 평점과 즐겨찾기를 한 트랜잭션에 저장한다([saveRating]의 useMovieRecord).
class MovieDetailViewModel extends ChangeNotifier {
  MovieDetailViewModel(
    this._ratingService,
    this._store,
    this._auth,
    this.movie, {
    this.movieRecordService,
  });

  final RatingApiService _ratingService;

  /// 통합 저장 Service. 없으면 평점 등록 API만 쓴다.
  final MovieRecordApiService? movieRecordService;
  final SessionRatingsStore _store;
  final AuthViewModel _auth;

  /// 제목·포스터는 TMDB DTO를 쓰고, 평점 요청의 movieId는 이 DTO의 id다.
  final TmdbMovieDto movie;

  SubmitStatus submitStatus = SubmitStatus.idle;

  /// 실패 안내. 400·404·409는 서버 message를 그대로 담는다.
  String? submitMessage;

  /// 실패한 요청의 서버 code. 화면 문구가 아니라 다음 행동을 정할 때 쓴다.
  String? submitCode;

  /// 실패했을 때 Dialog를 닫고 Snackbar로 안내할지. false면 Dialog 안에 이유를 보여 준다.
  bool submitClosesDialog = false;

  /// 통합 저장으로 즐겨찾기까지 저장됐는지. 화면이 북마크를 서버 값으로 다시 맞출 때 쓴다.
  bool savedFavorite = false;

  /// 이 화면에서 등록에 성공한 점수. 상세 요약에 "내 평점"으로 보여준다.
  int? myScore;

  bool _disposed = false;

  /// 기존 평점 등록(`POST /v8/ratings`)만 한다. 이미 즐겨찾기한 영화이거나 평점만 저장할 때.
  Future<void> createRating({required int score, String? comment}) =>
      saveRating(score: score, comment: comment);

  /// 평점을 저장한다.
  ///
  /// - [useMovieRecord]가 false: `POST /v8/ratings`로 평점만 저장
  /// - true: `POST /v8/movie-records`에 [addToFavorites]를 함께 보내 한 번에 저장
  ///   (서버가 한 트랜잭션으로 처리하므로 하나라도 실패하면 둘 다 저장되지 않는다)
  Future<void> saveRating({
    required int score,
    String? comment,
    bool useMovieRecord = false,
    bool addToFavorites = false,
  }) async {
    if (submitStatus == SubmitStatus.submitting) return;
    final recordService = movieRecordService;
    final sessionVersion = _auth.sessionVersion;
    submitStatus = SubmitStatus.submitting;
    submitMessage = null;
    submitCode = null;
    submitClosesDialog = false;
    savedFavorite = false;
    notifyListeners();

    bool isStale() => _disposed || sessionVersion != _auth.sessionVersion;

    try {
      final RatingDto created;
      if (useMovieRecord && recordService != null) {
        final record = await recordService.createMovieRecord(
          CreateMovieRecordRequest(
            movieId: movie.id,
            score: score,
            comment: comment,
            addToFavorites: addToFavorites,
          ),
        );
        created = record.rating;
        savedFavorite = record.favorite != null;
      } else {
        created = await _ratingService.createRating(
          CreateRatingRequest(
            movieId: movie.id,
            score: score,
            comment: comment,
          ),
        );
      }
      if (isStale()) return;
      _store.upsert(sessionVersion, created);
      submitStatus = SubmitStatus.success;
      myScore = created.score;
    } on DioException catch (error) {
      if (isStale()) return;
      final code = apiErrorCode(error);
      submitStatus = SubmitStatus.error;
      submitCode = code;
      submitMessage = _failureMessage(error, code);
      // 다시 저장해도 같은 결과인 code는 Dialog를 닫고 Snackbar로 알린다.
      // 입력값 오류(COMMON400)와 네트워크 실패는 Dialog를 열어 둔 채 입력을 유지한다.
      submitClosesDialog =
          code == 'RATING409_1' ||
          code == 'FAVORITE409_1' ||
          code == 'MEMBER404_1' ||
          isSessionExpiredCode(code);
      if (isSessionExpiredCode(code)) {
        await _auth.expireSession(version: sessionVersion);
        if (_disposed) return;
      }
    } on StateError {
      if (isStale()) return;
      submitStatus = SubmitStatus.error;
      submitMessage = '등록 결과를 확인하지 못했습니다. 잠시 후 다시 확인해 주세요.';
      submitCode = null;
    } on FormatException {
      if (isStale()) return;
      submitStatus = SubmitStatus.error;
      submitMessage = '등록 결과를 확인하지 못했습니다. 잠시 후 다시 확인해 주세요.';
      submitCode = null;
    }
    if (!_disposed) notifyListeners();
  }

  String _failureMessage(DioException error, String? code) {
    if (error.response == null) return '네트워크 연결을 확인한 뒤 다시 시도해 주세요.';
    return switch (code) {
      'RATING409_1' =>
        '${RatingWriteException.fromDio(error).message} 마이페이지에서 기존 기록을 확인해 주세요.',
      'FAVORITE409_1' => '이미 즐겨찾기한 영화라 평점도 저장되지 않았습니다. 즐겨찾기 체크를 끄고 다시 저장해 주세요.',
      _ => RatingWriteException.fromDio(error).message,
    };
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
