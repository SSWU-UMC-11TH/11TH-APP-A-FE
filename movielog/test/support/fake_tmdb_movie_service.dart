import 'dart:async';

import 'package:dio/dio.dart';
import 'package:movielog/data/models/tmdb_genre_dto.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/data/models/tmdb_movie_page.dart';
import 'package:movielog/data/services/tmdb_movie_service.dart';

TmdbMovieDto fixtureMovie(int id, {String? title, String? posterPath}) {
  return TmdbMovieDto(
    id: id,
    title: title ?? '영화 $id',
    overview: '줄거리 $id',
    posterPath: posterPath,
    backdropPath: null,
    releaseDate: '2025-01-01',
    genreIds: const [28],
    voteAverage: 7.5,
    popularity: 100,
  );
}

const List<TmdbGenreDto> fixtureGenres = [
  TmdbGenreDto(id: 28, name: '액션'),
  TmdbGenreDto(id: 35, name: '코미디'),
  TmdbGenreDto(id: 18, name: '드라마'),
];

/// TMDB 서버 대신 fixture를 돌려주는 Service.
///
/// Discover 요청의 page·genreId를 기록해 ViewModel이 어떤 조건으로 요청했는지 확인한다.
class FakeTmdbMovieService implements TmdbMovieService {
  FakeTmdbMovieService({
    List<TmdbMovieDto>? popular,
    this.genres = fixtureGenres,
    TmdbMoviePageDto Function(int page, int? genreId)? discover,
    TmdbMoviePageDto Function(int page, String query)? search,
  }) : popular = popular ?? [for (var id = 1; id <= 20; id++) fixtureMovie(id)],
       discover = discover ?? pagedDiscover(totalPages: 5),
       search = search ?? pagedSearch(totalPages: 2);

  List<TmdbMovieDto> popular;
  List<TmdbGenreDto> genres;
  TmdbMoviePageDto Function(int page, int? genreId) discover;
  TmdbMoviePageDto Function(int page, String query) search;

  bool failPopular = false;
  bool failGenres = false;
  bool failDiscover = false;
  bool failSearch = false;

  /// 여기에 든 page는 Discover가 통신 실패로 끝난다(다음 page 재시도 확인용).
  Set<int> failDiscoverPages = {};

  /// 설정하면 Search 응답이 이 Completer가 끝날 때까지 기다린다.
  /// [searchGates]에 검색어별로 넣으면 그 검색어만 기다린다.
  Completer<void>? searchGate;
  Map<String, Completer<void>> searchGates = {};
  final List<({int page, String query})> searchCalls = [];

  /// 설정하면 Discover 응답이 이 Completer가 끝날 때까지 기다린다.
  Completer<void>? discoverGate;

  final List<({int page, int? genreId})> discoverCalls = [];

  /// 상세 조회 결과. 값이 없는 movieId는 TMDB 404처럼 null을 돌려준다.
  Map<int, TmdbMovieDto> detailById = {};

  /// 여기에 든 movieId는 상세 조회가 통신 실패(DioException)로 끝난다.
  Set<int> failDetailIds = {};

  final List<int> detailCalls = [];

  /// 검색어마다 다른 제목을 갖는 [perPage]개짜리 페이지를 [totalPages]만큼 돌려준다.
  /// 검색어가 "없는영화"면 빈 결과다.
  static TmdbMoviePageDto Function(int, String) pagedSearch({
    required int totalPages,
    int perPage = 10,
  }) {
    return (int page, String query) {
      if (query == '없는영화') {
        return const TmdbMoviePageDto(
          page: 1,
          results: [],
          totalPages: 0,
          totalResults: 0,
        );
      }
      final base =
          500000 + query.hashCode.abs() % 1000 * 1000 + (page - 1) * perPage;
      return TmdbMoviePageDto(
        page: page,
        results: [
          for (var i = 1; i <= perPage; i++)
            fixtureMovie(
              base + i,
              title: '$query 결과 ${(page - 1) * perPage + i}',
            ),
        ],
        totalPages: totalPages,
        totalResults: totalPages * perPage,
      );
    };
  }

  /// 장르마다 다른 id를 갖는 20개짜리 페이지를 [totalPages]만큼 돌려준다.
  static TmdbMoviePageDto Function(int, int?) pagedDiscover({
    required int totalPages,
    int perPage = 20,
  }) {
    return (int page, int? genreId) {
      final base = (genreId ?? 0) * 10000 + (page - 1) * perPage;
      return TmdbMoviePageDto(
        page: page,
        results: [for (var i = 1; i <= perPage; i++) fixtureMovie(base + i)],
        totalPages: totalPages,
        totalResults: totalPages * perPage,
      );
    };
  }

  DioException _error(String path) => DioException(
    requestOptions: RequestOptions(path: path),
    type: DioExceptionType.connectionError,
  );

  @override
  Future<TmdbMoviePageDto> fetchPopular({int page = 1}) async {
    if (failPopular) throw _error('/movie/popular');
    return TmdbMoviePageDto(
      page: page,
      results: popular,
      totalPages: 1,
      totalResults: popular.length,
    );
  }

  @override
  Future<TmdbMoviePageDto> discoverMovies({
    required int page,
    int? genreId,
  }) async {
    discoverCalls.add((page: page, genreId: genreId));
    final gate = discoverGate;
    if (gate != null) await gate.future;
    if (failDiscover || failDiscoverPages.contains(page)) {
      throw _error('/discover/movie');
    }
    return discover(page, genreId);
  }

  @override
  Future<TmdbMoviePageDto> searchMovies({
    required int page,
    required String query,
  }) async {
    searchCalls.add((page: page, query: query));
    final gate = searchGates[query] ?? searchGate;
    if (gate != null) await gate.future;
    if (failSearch) throw _error('/search/movie');
    return search(page, query);
  }

  @override
  Future<List<TmdbGenreDto>> fetchGenres() async {
    if (failGenres) throw _error('/genre/movie/list');
    return genres;
  }

  @override
  Future<TmdbMovieDto> fetchMovieDetail(int movieId) async {
    final movie = await findMovieById(movieId);
    if (movie == null) {
      final options = RequestOptions(path: '/movie/$movieId');
      throw DioException(
        requestOptions: options,
        response: Response(requestOptions: options, statusCode: 404),
        type: DioExceptionType.badResponse,
      );
    }
    return movie;
  }

  @override
  Future<TmdbMovieDto?> findMovieById(int movieId) async {
    detailCalls.add(movieId);
    if (failDetailIds.contains(movieId)) throw _error('/movie/$movieId');
    return detailById[movieId];
  }
}
