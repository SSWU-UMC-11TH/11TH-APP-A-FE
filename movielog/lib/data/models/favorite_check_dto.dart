/// 특정 영화의 즐겨찾기 여부 (FavoriteStatusResponseDto).
///
/// 응답 result에는 `isFavorite`만 있고 movieId가 없으므로
/// 요청에 사용한 movieId를 [FavoriteCheckDto.fromJson]에 따로 넘긴다.
class FavoriteCheckDto {
  const FavoriteCheckDto({required this.movieId, required this.isFavorite});

  factory FavoriteCheckDto.fromJson(Object? json, {required int movieId}) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('FavoriteCheckDto must be a JSON object.');
    }
    final isFavorite = json['isFavorite'];
    if (isFavorite is! bool) {
      throw const FormatException('isFavorite must be a boolean.');
    }
    return FavoriteCheckDto(movieId: movieId, isFavorite: isFavorite);
  }

  final int movieId;
  final bool isFavorite;
}
