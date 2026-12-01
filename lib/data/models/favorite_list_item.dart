import 'favorite_response_dto.dart';
import 'tmdb_movie_dto.dart';

// MovieLog 즐겨찾기와 TMDB 영화 정보를 movieId로 합친 목록 카드 데이터
class FavoriteListItem {
  const FavoriteListItem({
    required this.favorite,
    this.movie,
    this.errorMessage,
  });

  final FavoriteResponseDto favorite;
  // TMDB 조회에 실패하면 null이고, 카드는 placeholder로 남긴다.
  final TmdbMovieDto? movie;
  final String? errorMessage;

  bool get hasMovie => movie != null;
}
