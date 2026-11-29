import 'favorite_response_dto.dart';
import 'rating_dto.dart';

/// 평점·즐겨찾기 통합 저장 요청 body (`POST /v8/movie-records`, CreateMovieRecordDto).
///
/// memberId는 넣지 않는다. 서버가 JWT로 회원을 식별한다.
class CreateMovieRecordRequest {
  const CreateMovieRecordRequest({
    required this.movieId,
    required this.score,
    this.comment,
    required this.addToFavorites,
  });

  final int movieId;

  /// 1~5 정수
  final int score;

  /// 선택. 비어 있으면 body에서 뺀다.
  final String? comment;

  /// 필수 boolean. false면 응답의 favorite이 null이다.
  final bool addToFavorites;

  Map<String, dynamic> toJson() => {
    'movieId': movieId,
    'score': score,
    if (comment != null && comment!.isNotEmpty) 'comment': comment,
    'addToFavorites': addToFavorites,
  };
}

/// 통합 저장 응답 result (MovieRecordResponseDto).
///
/// 서버가 한 트랜잭션으로 처리하므로 성공하면 [rating]은 항상 있고,
/// [favorite]은 addToFavorites가 true였을 때만 있다.
class MovieRecordResponse {
  const MovieRecordResponse({required this.rating, this.favorite});

  factory MovieRecordResponse.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('MovieRecordResponse must be a JSON object.');
    }
    final favorite = json['favorite'];
    return MovieRecordResponse(
      rating: RatingDto.fromJson(json['rating'] as Map<String, dynamic>),
      favorite: favorite == null
          ? null
          : FavoriteResponseDto.fromJson(favorite),
    );
  }

  final RatingDto rating;
  final FavoriteResponseDto? favorite;
}
