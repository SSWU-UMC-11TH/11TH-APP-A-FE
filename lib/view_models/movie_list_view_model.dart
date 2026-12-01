import 'package:flutter/foundation.dart';

import '../data/models/tmdb_genre_dto.dart';
import '../data/services/genre_preference.dart';
import '../data/services/tmdb_movie_service.dart';

// 9주차부터 영화 목록은 PagedMoviesViewModel이 page 단위로 불러오고,
// 이 ViewModel은 장르 Chip과 마지막 선택 장르 저장(4주차)만 맡는다.
class MovieListViewModel extends ChangeNotifier {
  MovieListViewModel(this._service, {GenrePreference? genrePreference})
    : _genrePreference = genrePreference ?? GenrePreference();

  final TmdbMovieService _service;
  final GenrePreference _genrePreference;

  List<TmdbGenreDto> genres = const [];
  // 카드에서 genre_ids를 이름으로 바꿀 때 사용한다.
  Map<int, String> genreNameById = const {};
  // null이면 전체를 뜻한다.
  int? selectedGenreId;
  bool _disposed = false;

  // 장르 목록과 저장된 장르를 불러와 첫 목록을 요청할 장르를 돌려준다.
  // 장르 조회가 실패해도 '전체'로 영화 목록은 보여줄 수 있다.
  Future<int?> loadGenres() async {
    try {
      genres = await _service.fetchGenres();
      genreNameById = {for (final genre in genres) genre.id: genre.name};
      final savedGenreId = await _genrePreference.read();
      // 저장된 장르가 현재 장르 목록에 없으면 전체로 둔다.
      selectedGenreId = genres.any((genre) => genre.id == savedGenreId)
          ? savedGenreId
          : null;
    } catch (error) {
      debugPrint('[MovieList] 장르 조회 실패: $error');
      selectedGenreId = null;
    }
    if (!_disposed) notifyListeners();
    return selectedGenreId;
  }

  // 바뀌었으면 true를 돌려준다. 같은 장르를 다시 누르면 요청하지 않는다.
  bool selectGenre(int? genreId) {
    if (genreId == selectedGenreId) return false;
    selectedGenreId = genreId;
    _genrePreference.save(genreId).ignore();
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
