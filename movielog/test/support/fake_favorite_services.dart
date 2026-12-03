import 'dart:async';

import 'package:movielog/data/models/favorite_check_dto.dart';
import 'package:movielog/data/models/favorite_response_dto.dart';
import 'package:movielog/data/models/movie_record_models.dart';
import 'package:movielog/data/models/rating_dto.dart';
import 'package:movielog/data/services/favorite_api_service.dart';
import 'package:movielog/data/services/movie_record_api_service.dart';

import 'fake_movie_log_services.dart';

/// 워크북 서버 대신 메모리로 `/v8/favorites`를 처리하는 Service.
///
/// 서버처럼 요청 시점의 토큰([tokenStorage])으로 사용자를 구분한다.
/// memberId는 받지 않는다.
class FakeFavoriteApiService implements FavoriteApiService {
  FakeFavoriteApiService(this.tokenStorage);

  final MemoryTokenStorage tokenStorage;

  /// 토큰 → (movieId → 즐겨찾기)
  final Map<String, Map<int, FavoriteResponseDto>> server = {};

  bool failNetwork = false;
  bool expired = false;

  /// 설정하면 등록·해제가 이 서버 오류로 끝난다(서버 상태는 바뀌지 않음).
  FakeFailure? addFailure;
  FakeFailure? deleteFailure;

  /// 설정하면 목록 조회가 이 Completer가 끝날 때까지 기다린다.
  Completer<void>? listGate;

  /// 설정하면 여부 조회가 이 Completer가 끝날 때까지 기다린다.
  Completer<void>? checkGate;

  /// 설정하면 등록·해제가 이 Completer가 끝날 때까지 기다린다.
  Completer<void>? writeGate;

  final List<int> addCalls = [];
  final List<int> deleteCalls = [];
  final List<int> checkCalls = [];
  int listCalls = 0;

  int _nextFavoriteId = 1;

  /// 테스트 준비용: [token] 사용자의 즐겨찾기로 [movieIds]를 넣어 둔다.
  void seed(String token, List<int> movieIds) {
    final mine = server.putIfAbsent(token, () => {});
    for (final id in movieIds) {
      mine[id] = FavoriteResponseDto(
        favoriteId: _nextFavoriteId++,
        movieId: id,
        createdAt: DateTime.utc(2026, 11, 30, 12),
      );
    }
  }

  Map<int, FavoriteResponseDto> _mine(String path) {
    if (failNetwork) throw fakeDioError(path);
    final token = tokenStorage.token;
    if (token == null) {
      throw fakeDioError(path, statusCode: 401, code: 'AUTH401_2');
    }
    if (expired) throw fakeDioError(path, statusCode: 401, code: 'AUTH401_4');
    return server.putIfAbsent(token, () => {});
  }

  @override
  Future<FavoriteResponseDto> addFavorite({required int movieId}) async {
    addCalls.add(movieId);
    // 요청을 보낸 시점의 토큰으로 사용자를 정한다(응답만 늦게 온다).
    final mine = _mine('/v8/favorites');
    final gate = writeGate;
    if (gate != null) await gate.future;
    final failure = addFailure;
    if (failure != null) {
      throw fakeDioError(
        '/v8/favorites',
        statusCode: failure.status,
        code: failure.code,
        message: failure.message,
      );
    }
    if (mine.containsKey(movieId)) {
      throw fakeDioError(
        '/v8/favorites',
        statusCode: 409,
        code: 'FAVORITE409_1',
        message: '이미 이 영화를 즐겨찾기하셨습니다.',
      );
    }
    final created = FavoriteResponseDto(
      favoriteId: _nextFavoriteId++,
      movieId: movieId,
      createdAt: DateTime.utc(2026, 11, 30, 12),
    );
    mine[movieId] = created;
    return created;
  }

  @override
  Future<List<FavoriteResponseDto>> fetchMyFavorites() async {
    listCalls++;
    final mine = _mine('/v8/favorites');
    final snapshot = mine.values.toList();
    final gate = listGate;
    if (gate != null) await gate.future;
    return snapshot;
  }

  @override
  Future<FavoriteCheckDto> checkFavorite({required int movieId}) async {
    checkCalls.add(movieId);
    final mine = _mine('/v8/favorites/$movieId');
    final gate = checkGate;
    if (gate != null) await gate.future;
    return FavoriteCheckDto(
      movieId: movieId,
      isFavorite: mine.containsKey(movieId),
    );
  }

  @override
  Future<void> deleteFavorite({required int movieId}) async {
    deleteCalls.add(movieId);
    final path = '/v8/favorites/$movieId';
    final mine = _mine(path);
    final gate = writeGate;
    if (gate != null) await gate.future;
    final failure = deleteFailure;
    if (failure != null) {
      throw fakeDioError(
        path,
        statusCode: failure.status,
        code: failure.code,
        message: failure.message,
      );
    }
    if (mine.remove(movieId) == null) {
      throw fakeDioError(
        path,
        statusCode: 404,
        code: 'FAVORITE404_1',
        message: '즐겨찾기한 영화를 찾을 수 없습니다.',
      );
    }
  }
}

/// `POST /v8/movie-records`를 메모리로 처리한다. 한 트랜잭션처럼 하나라도 실패하면 둘 다 저장하지 않는다.
class FakeMovieRecordApiService implements MovieRecordApiService {
  FakeMovieRecordApiService(this.favorites, this.ratings);

  final FakeFavoriteApiService favorites;
  final FakeRatingApiService ratings;

  FakeFailure? failure;
  bool failNetwork = false;
  final List<Map<String, dynamic>> calls = [];

  @override
  Future<MovieRecordResponse> createMovieRecord(
    CreateMovieRecordRequest request,
  ) async {
    final body = request.toJson();
    calls.add(body);
    const path = '/v8/movie-records';
    if (failNetwork) throw fakeDioError(path);
    final f = failure;
    if (f != null) {
      throw fakeDioError(
        path,
        statusCode: f.status,
        code: f.code,
        message: f.message,
      );
    }
    final token = favorites.tokenStorage.token!;
    final mine = favorites.server.putIfAbsent(token, () => {});
    final add = body['addToFavorites'] as bool;
    if (add && mine.containsKey(request.movieId)) {
      throw fakeDioError(
        path,
        statusCode: 409,
        code: 'FAVORITE409_1',
        message: '이미 이 영화를 즐겨찾기하셨습니다.',
      );
    }
    final rating = RatingDto(
      ratingId: 900 + calls.length,
      movieId: request.movieId,
      score: request.score,
      comment: request.comment,
      createdAt: DateTime.utc(2026, 11, 30, 12),
      updatedAt: DateTime.utc(2026, 11, 30, 12),
    );
    ratings.server[rating.ratingId] = rating;
    FavoriteResponseDto? favorite;
    if (add) {
      favorite = FavoriteResponseDto(
        favoriteId: 700 + calls.length,
        movieId: request.movieId,
        createdAt: DateTime.utc(2026, 11, 30, 12),
      );
      mine[request.movieId] = favorite;
    }
    return MovieRecordResponse(rating: rating, favorite: favorite);
  }
}
