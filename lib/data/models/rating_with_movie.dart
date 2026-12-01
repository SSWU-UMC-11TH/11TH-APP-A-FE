import 'rating_dto.dart';
import 'tmdb_movie_dto.dart';

// 평점의 주인은 자체 백엔드라 영화 정보를 못 찾아도 평점은 남긴다.
class RatingWithMovie {
  const RatingWithMovie({required this.rating, this.movie});

  final RatingDto rating;
  // TMDB에서 찾지 못했으면 null이다.
  final TmdbMovieDto? movie;
}
