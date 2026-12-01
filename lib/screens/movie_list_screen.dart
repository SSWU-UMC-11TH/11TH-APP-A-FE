import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../view_models/load_phase.dart';
import '../view_models/movie_list_view_model.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/genre_filter_chips.dart';
import '../widgets/movie_grid.dart';
import '../widgets/movie_list_empty.dart';
import '../widgets/movie_list_error.dart';
import '../widgets/movie_list_loading.dart';
import '../widgets/movie_page_footer.dart';
import '../widgets/search_header.dart';

class MovieListScreen extends StatefulWidget {
  const MovieListScreen({super.key});

  @override
  State<MovieListScreen> createState() => _MovieListScreenState();
}

class _MovieListScreenState extends State<MovieListScreen> {
  @override
  void initState() {
    super.initState();
    // 저장된 장르를 먼저 읽고 그 장르의 첫 page를 요청한다.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final genreViewModel = context.read<MovieListViewModel>();
      final paged = context.read<PagedMoviesViewModel>();
      final genreId = await genreViewModel.loadGenres();
      if (mounted) paged.loadInitial(genreId: genreId);
    });
  }

  void _selectGenre(int? genreId) {
    final changed = context.read<MovieListViewModel>().selectGenre(genreId);
    // 장르가 바뀌면 이전 목록을 비우고 첫 page부터 다시 불러온다.
    if (changed) {
      context.read<PagedMoviesViewModel>().loadInitial(genreId: genreId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SearchHeader(
                title: '영화',
                onSearchTap: () => context.push('/movies/search'),
              ),
            ),
            const SizedBox(height: 8),
            Consumer2<MovieListViewModel, PagedMoviesViewModel>(
              builder: (context, genreViewModel, paged, child) {
                return GenreFilterChips(
                  genres: genreViewModel.genres,
                  selectedGenreId: genreViewModel.selectedGenreId,
                  // 첫 page 요청 중에는 장르를 바꾸지 못하게 막는다.
                  enabled: paged.phase != LoadPhase.loading,
                  onSelected: _selectGenre,
                );
              },
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Consumer2<MovieListViewModel, PagedMoviesViewModel>(
                builder: (context, genreViewModel, paged, child) {
                  return switch (paged.phase) {
                    LoadPhase.idle ||
                    LoadPhase.loading => const MovieListLoading(),
                    LoadPhase.error => MovieListError(
                      message: paged.errorMessage,
                      onRetry: () => paged.loadInitial(
                        genreId: genreViewModel.selectedGenreId,
                      ),
                    ),
                    LoadPhase.empty => const MovieListEmpty(),
                    LoadPhase.ready => MovieGrid(
                      movies: paged.movies,
                      genreNameById: genreViewModel.genreNameById,
                      footer: MoviePageFooter(vm: paged),
                    ),
                  };
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
