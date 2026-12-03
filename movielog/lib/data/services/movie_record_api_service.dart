import 'package:dio/dio.dart';

import '../models/common_response.dart';
import '../models/movie_record_models.dart';

/// 평점·즐겨찾기 통합 저장 API(`POST /v8/movie-records`, Challenge).
///
/// 보호용 Dio를 주입받는다. 평점과 즐겨찾기 중 하나라도 실패하면 둘 다 저장되지 않는다.
class MovieRecordApiService {
  MovieRecordApiService(this._dio);

  final Dio _dio;

  Future<MovieRecordResponse> createMovieRecord(
    CreateMovieRecordRequest request,
  ) async {
    final response = await _dio.post(
      '/v8/movie-records',
      data: request.toJson(),
    );
    final body = CommonResponse<MovieRecordResponse>.fromJson(
      response.data as Map<String, dynamic>,
      MovieRecordResponse.fromJson,
    );
    final result = body.result;
    if (result == null) throw StateError('영화 기록 result가 없습니다.');
    return result;
  }
}
