import 'package:dio/dio.dart';

import '../models/common_response.dart';
import '../models/movie_record_models.dart';
import '../models/rating_dto.dart';
import '../models/rating_request.dart';

// v7 등록·수정 result는 Rating 객체다.
RatingDto parseRatingResult(Object? data) {
  if (data is! Map<String, dynamic>) {
    throw StateError('평점 응답 형식이 올바르지 않습니다.');
  }
  final common = CommonResponse<RatingDto>.fromJson(
    data,
    (value) => RatingDto.fromJson(value as Map<String, dynamic>),
  );
  final rating = common.result;
  if (rating == null) throw StateError('평점 result가 없습니다.');
  return rating;
}

List<RatingDto> parseRatingList(Object? data) {
  if (data is! List) throw StateError('평점 목록 응답은 배열이어야 합니다.');
  return data
      .map((value) => RatingDto.fromJson(value as Map<String, dynamic>))
      .toList();
}

// 조회는 공개 Client, 등록·수정·삭제는 보호 Client로 보낸다.
class RatingApiService {
  RatingApiService(this._publicDio, this._authDio);
  final Dio _publicDio;
  final Dio _authDio;

  // 공개 조회: 직접 배열, 토큰 없음
  Future<List<RatingDto>> fetchMemberRatings(int memberId) async {
    final response = await _publicDio.get('/v8/members/$memberId/ratings');
    return parseRatingList(response.data);
  }

  // memberId는 path·body 어디에도 넣지 않는다. 사용자는 토큰으로 식별된다.
  Future<RatingDto> createRating(CreateRatingRequest request) async {
    final response = await _authDio.post('/v8/ratings', data: request.toJson());
    return parseRatingResult(response.data);
  }

  // PATCH는 전체 교체라 comment를 생략하면 기존 후기가 null로 지워진다.
  Future<RatingDto> updateRating({
    required int ratingId,
    required int score,
    String? comment,
  }) async {
    final response = await _authDio.patch(
      '/v8/ratings/$ratingId',
      data: {'score': score, 'comment': comment},
    );
    return parseRatingResult(response.data);
  }

  // 평점과 즐겨찾기를 한 트랜잭션으로 저장한다. 하나라도 실패하면 둘 다 저장되지 않는다.
  Future<MovieRecordResult> createMovieRecord(
    MovieRecordRequest request,
  ) async {
    final response = await _authDio.post(
      '/v8/movie-records',
      data: request.toJson(),
    );
    final body = CommonResponse<MovieRecordResult>.fromJson(
      response.data as Map<String, dynamic>,
      MovieRecordResult.fromJson,
    );
    final result = body.result;
    if (result == null) throw StateError('영화 기록 result가 없습니다.');
    return result;
  }

  // v7 삭제 성공은 204가 아니라 result가 null인 200이다.
  Future<void> deleteRating(int ratingId) async {
    final response = await _authDio.delete('/v8/ratings/$ratingId');
    if (response.statusCode != 200) {
      throw StateError('예상하지 못한 삭제 응답: ${response.statusCode}');
    }
  }
}

// 같은 404라도 회원·평점처럼 대상이 달라 서버 message를 그대로 쓴다.
String writeErrorMessage(DioException error) {
  final common = CommonResponse.tryParseError(error.response?.data);
  return common?.message ?? '요청에 실패했습니다. 잠시 후 다시 시도해 주세요.';
}
