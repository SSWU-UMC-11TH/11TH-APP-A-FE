import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/genre_chip_list.dart';
import '../widgets/movie_card.dart';
import '../widgets/movie_list_empty.dart';
import '../widgets/movie_list_error.dart';
import '../widgets/movie_list_loading.dart';
import '../widgets/movie_page_footer.dart';

/// 영화 목록 화면.
///
/// 9주차: 5주차의 "Discover 최대 30개 수집" 대신 [PagedMoviesViewModel]로 첫 page만 보여 주고
/// 아래로 스크롤해 끝에 가까워지면 다음 page를 자동으로 붙인다(Challenge 무한 스크롤).
/// 다음 page 조회에 실패하면 기존 카드는 그대로 두고 하단에 "다음 페이지 다시 시도"가 보인다.
///
/// 장르 Chip·하단 NavigationBar는 그대로 두고, AppBar 오른쪽 검색 아이콘으로 검색 화면에 들어간다.
class MovieListScreen extends StatefulWidget {
  const MovieListScreen({super.key});

  /// 남은 스크롤 거리가 이 값 이하가 되면 다음 page를 요청한다.
  static const double loadMoreThreshold = 300;

  @override
  State<MovieListScreen> createState() => _MovieListScreenState();
}

class _MovieListScreenState extends State<MovieListScreen> {
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter > MovieListScreen.loadMoreThreshold) {
      return;
    }
    final PagedMoviesViewModel vm = context.read<PagedMoviesViewModel>();
    // 실패한 뒤에는 자동으로 다시 요청하지 않고 사용자가 재시도 버튼을 누르게 한다.
    if (vm.loadMoreError != null) return;
    // 중복 요청 방지(isLoadingMore·hasMore·phase)는 ViewModel이 그대로 맡는다.
    vm.loadNextPage();
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const Text(
                  '영화',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
                IconButton(
                  tooltip: '영화 검색',
                  onPressed: () => context.push('/movies/search'),
                  icon: const Icon(Icons.search, color: AppColors.title),
                ),
              ],
            ),
          ),
          Consumer<PagedMoviesViewModel>(
            builder: (context, vm, child) {
              return GenreChipList(
                genres: vm.genres,
                selectedGenreId: vm.selectedGenreId,
                // 첫 page를 불러오는 중에는 장르를 바꾸지 못하게 Chip을 잠근다.
                enabled: vm.phase != LoadPhase.loading,
                onGenreSelected: (int? genreId) {
                  if (_scroll.hasClients) _scroll.jumpTo(0);
                  vm.selectGenre(genreId);
                },
              );
            },
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Consumer<PagedMoviesViewModel>(
              builder: (context, vm, child) {
                return switch (vm.phase) {
                  LoadPhase.idle ||
                  LoadPhase.loading => const MovieListLoading(),
                  LoadPhase.error => MovieListError(
                    message: vm.errorMessage,
                    onRetry: vm.retryInitial,
                  ),
                  LoadPhase.empty => const MovieListEmpty(),
                  LoadPhase.ready => _PagedMovieGrid(
                    vm: vm,
                    controller: _scroll,
                  ),
                };
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 2열 영화 카드 Grid + 하단 footer(추가 로딩·재시도·끝 안내).
class _PagedMovieGrid extends StatelessWidget {
  const _PagedMovieGrid({required this.vm, required this.controller});

  final PagedMoviesViewModel vm;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      controller: controller,
      // 첫 page가 화면보다 짧아도 스크롤이 생기도록 해서 다음 page 요청을 시작할 수 있게 한다.
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
          sliver: SliverGrid.builder(
            itemCount: vm.movies.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 14,
              mainAxisSpacing: 20,
              childAspectRatio: 0.58,
            ),
            itemBuilder: (BuildContext context, int index) {
              final movie = vm.movies[index];
              return MovieCard(key: ValueKey<int>(movie.id), movie: movie);
            },
          ),
        ),
        SliverToBoxAdapter(
          child: MoviePageFooter(vm: vm, showLoadMoreButton: false),
        ),
      ],
    );
  }
}
