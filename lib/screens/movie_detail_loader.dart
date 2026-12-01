import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models/tmdb_movie_dto.dart';
import '../data/services/rating_api_service.dart';
import '../data/services/tmdb_movie_service.dart';
import '../view_models/auth_view_model.dart';
import '../view_models/movie_detail_view_model.dart';
import '../view_models/session_ratings_store.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/movie_list_loading.dart';
import 'movie_detail_screen.dart';

// extra가 없는 직접 접근·Deep Link에서도 movieId로 TMDB 영화를 다시 조회한다.
class MovieDetailLoader extends StatefulWidget {
  const MovieDetailLoader({
    super.key,
    required this.movieId,
    this.initialMovie,
  });

  final int movieId;
  final TmdbMovieDto? initialMovie;

  @override
  State<MovieDetailLoader> createState() => _MovieDetailLoaderState();
}

class _MovieDetailLoaderState extends State<MovieDetailLoader> {
  // build마다 새 Future를 만들지 않도록 initState에서 한 번만 만든다.
  late final Future<TmdbMovieDto> _movieFuture;

  @override
  void initState() {
    super.initState();
    final initialMovie = widget.initialMovie;
    _movieFuture = initialMovie != null
        ? Future.value(initialMovie)
        : context.read<TmdbMovieService>().fetchMovieDetail(widget.movieId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<TmdbMovieDto>(
      future: _movieFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: MovieListLoading());
        }
        final movie = snapshot.data;
        if (snapshot.hasError || movie == null) {
          return const MovieDetailMessage(message: '영화를 불러오지 못했습니다.');
        }
        return ChangeNotifierProvider<MovieDetailViewModel>(
          create: (context) => MovieDetailViewModel(
            context.read<RatingApiService>(),
            context.read<AuthViewModel>(),
            context.read<SessionRatingsStore>(),
            movie,
          ),
          child: const MovieDetailScreen(),
        );
      },
    );
  }
}

class MovieDetailMessage extends StatelessWidget {
  const MovieDetailMessage({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: 'Cinema Archive',
        centerTitle: true,
        onBack: () => Navigator.maybePop(context),
      ),
      body: Center(child: Text(message)),
    );
  }
}
