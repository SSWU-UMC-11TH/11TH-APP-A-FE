import 'favorite_response_dto.dart';
import 'tmdb_movie_dto.dart';

/// 내 즐겨찾기 카드 한 장: MovieLog 즐겨찾기 정보 + TMDB 영화 정보.
///
/// TMDB 조회에 실패한 카드는 [movie]가 null이고 [errorMessage]를 갖는다.
/// 이 카드만 placeholder로 보여 주고 다시 조회하며, 다른 카드는 그대로 둔다.
class FavoriteListItem {
  const FavoriteListItem({
    required this.favorite,
    this.movie,
    this.errorMessage,
    this.isRetrying = false,
  });

  final FavoriteResponseDto favorite;
  final TmdbMovieDto? movie;
  final String? errorMessage;

  /// 이 카드의 TMDB 정보만 다시 조회하는 중인지.
  final bool isRetrying;

  bool get hasMovie => movie != null;
  int get movieId => favorite.movieId;
}
