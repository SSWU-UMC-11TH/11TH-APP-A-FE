import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models/tmdb_movie_dto.dart';
import '../theme/app_colors.dart';
import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/movie_page_footer.dart';
import '../widgets/movielog_button.dart';
import '../widgets/tmdb_poster_image.dart';

/// 영화 검색 화면(`/movies/search`).
///
/// - 검색어를 제출하면(키보드 검색·아이콘) page 1부터 요청한다. 빈 검색어는 서버에 보내지 않는다.
/// - Challenge: 입력을 멈추고 500ms가 지나면 마지막 검색어로 한 번만 자동 검색한다(debounce).
/// - 처음 진입(idle)과 결과 없음(empty)·오류(error)를 구분하고, 결과는 더 보기로 이어서 불러온다.
/// - 검색어가 바뀌면 이전 결과를 비우고, 이전 검색어의 늦은 응답은 ViewModel의 generation이 버린다.
///
/// 영화 목록과는 별도의 [PagedMoviesViewModel] 인스턴스를 쓴다.
class MovieSearchScreen extends StatefulWidget {
  const MovieSearchScreen({super.key, required this.onOpenMovie});

  final Future<void> Function(TmdbMovieDto movie) onOpenMovie;

  static const Duration debounceDuration = Duration(milliseconds: 500);

  @override
  State<MovieSearchScreen> createState() => _MovieSearchScreenState();
}

class _MovieSearchScreenState extends State<MovieSearchScreen> {
  final TextEditingController _text = TextEditingController();
  Timer? _debounce;
  String? _inputError;

  /// 제출(키보드 검색·검색 아이콘). 같은 검색어라도 다시 요청한다.
  void _submitSearch(String value) {
    _debounce?.cancel();
    final String query = value.trim();
    if (query.isEmpty) {
      setState(() => _inputError = '검색어를 입력해 주세요.');
      return;
    }
    if (_inputError != null) setState(() => _inputError = null);
    context.read<PagedMoviesViewModel>().loadInitial(query: query);
  }

  /// 입력할 때마다 이전 타이머를 취소하고 500ms 타이머를 새로 시작한다.
  void _onChanged(String value) {
    _debounce?.cancel();
    if (_inputError != null && value.trim().isNotEmpty) {
      setState(() => _inputError = null);
    }
    _debounce = Timer(MovieSearchScreen.debounceDuration, () {
      if (!mounted) return;
      final String query = value.trim();
      if (query.isEmpty) return; // 빈 검색어는 서버에 보내지 않는다.
      final PagedMoviesViewModel vm = context.read<PagedMoviesViewModel>();
      // 이미 같은 검색어의 결과(또는 요청)가 있으면 다시 보내지 않는다.
      if (query == vm.query && vm.phase != LoadPhase.error) return;
      vm.loadInitial(query: query);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(centerTitle: true, title: const Text('영화 검색')),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _text,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onChanged: _onChanged,
                    onSubmitted: _submitSearch,
                    decoration: InputDecoration(
                      hintText: '영화 제목을 입력하세요',
                      errorText: _inputError,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '검색',
                  onPressed: () => _submitSearch(_text.text),
                  icon: const Icon(Icons.search, color: AppColors.primary),
                ),
              ],
            ),
          ),
          Expanded(
            child: Consumer<PagedMoviesViewModel>(
              builder: (context, vm, _) {
                switch (vm.phase) {
                  case LoadPhase.idle:
                    return const _SearchMessage(
                      icon: Icons.search,
                      message: '검색어를 입력하면 영화를 찾아 드려요.',
                    );
                  case LoadPhase.loading:
                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    );
                  case LoadPhase.error:
                    return _SearchMessage(
                      icon: Icons.error_outline,
                      message: vm.errorMessage ?? '검색 결과를 불러오지 못했습니다.',
                      action: MovieLogButton(
                        label: '다시 시도',
                        width: 140,
                        onPressed: vm.retryInitial,
                      ),
                    );
                  case LoadPhase.empty:
                    return _SearchMessage(
                      icon: Icons.movie_outlined,
                      message: '"${vm.query}" 검색 결과가 없습니다.',
                    );
                  case LoadPhase.ready:
                    return ListView.builder(
                      itemCount: vm.movies.length + 1,
                      itemBuilder: (context, index) {
                        if (index == vm.movies.length) {
                          return MoviePageFooter(vm: vm);
                        }
                        final TmdbMovieDto movie = vm.movies[index];
                        return _SearchResultTile(
                          key: ValueKey<int>(movie.id),
                          movie: movie,
                          onTap: () => widget.onOpenMovie(movie),
                        );
                      },
                    );
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({
    super.key,
    required this.movie,
    required this.onTap,
  });

  final TmdbMovieDto movie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String? year = movie.releaseYear;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 44,
          height: 64,
          child: TmdbPosterImage(posterPath: movie.posterPath),
        ),
      ),
      title: Text(movie.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: year == null ? null : Text(year),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

class _SearchMessage extends StatelessWidget {
  const _SearchMessage({
    required this.icon,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 48, color: AppColors.label),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (action != null) ...<Widget>[
              const SizedBox(height: 20),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
