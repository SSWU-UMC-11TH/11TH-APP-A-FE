import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models/favorite_list_item.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../theme/app_colors.dart';
import '../view_models/favorites_view_model.dart';
import '../view_models/load_phase.dart';
import '../widgets/movie_card.dart';
import '../widgets/movielog_button.dart';

/// 내 즐겨찾기 화면(`/my/favorites`). root Navigator 위라 하단 NavigationBar가 보이지 않는다.
///
/// - 목록: 기존 영화 카드(포스터·평점·제목)로 2열 표시
/// - 빈 목록 / 목록 조회 오류(다시 시도) / 영화 정보 한 건 실패(그 카드만 placeholder + 정보 재조회)
/// - 카드를 눌러 상세에 다녀오면 목록을 다시 조회해, 상세에서 해제한 영화가 사라진다.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, required this.onOpenMovie});

  final Future<void> Function(TmdbMovieDto movie) onOpenMovie;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    // build에서 조회하지 않고, 첫 frame 뒤 한 번만 부른다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoritesViewModel>().refresh();
    });
  }

  Future<void> _open(FavoritesViewModel vm, TmdbMovieDto movie) async {
    await widget.onOpenMovie(movie);
    if (!mounted) return;
    // 상세에서 해제했을 수 있으므로 돌아오면 다시 조회한다. ViewModel이 같은 세션인지도 다시 확인한다.
    await vm.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(centerTitle: true, title: const Text('내 즐겨찾기')),
      body: Consumer<FavoritesViewModel>(
        builder: (context, vm, _) {
          switch (vm.phase) {
            case LoadPhase.idle:
            case LoadPhase.loading:
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            case LoadPhase.empty:
              return RefreshIndicator(
                onRefresh: vm.refresh,
                child: const _ScrollableMessage(
                  icon: Icons.bookmark_border,
                  title: '아직 즐겨찾기한 영화가 없습니다.',
                  body: '영화 상세에서 북마크를 눌러 추가해 보세요.',
                ),
              );
            case LoadPhase.error:
              return _ScrollableMessage(
                icon: Icons.error_outline,
                iconColor: AppColors.error,
                title: vm.errorMessage ?? '내 즐겨찾기 목록을 불러오지 못했습니다.',
                body: '네트워크 상태를 확인하고 다시 시도해 주세요.',
                action: MovieLogButton(
                  label: '다시 시도',
                  width: 140,
                  onPressed: vm.refresh,
                ),
              );
            case LoadPhase.ready:
              return RefreshIndicator(
                onRefresh: vm.refresh,
                child: GridView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  itemCount: vm.items.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 20,
                    childAspectRatio: 0.58,
                  ),
                  itemBuilder: (BuildContext context, int index) {
                    final FavoriteListItem item = vm.items[index];
                    final TmdbMovieDto? movie = item.movie;
                    if (movie == null) {
                      return _MissingMovieCard(
                        key: ValueKey<String>('missing-${item.movieId}'),
                        item: item,
                        onRetry: () => vm.retryMovie(item.movieId),
                      );
                    }
                    return GestureDetector(
                      key: ValueKey<int>(item.movieId),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _open(vm, movie),
                      child: MovieCardContent(movie: movie),
                    );
                  },
                ),
              );
          }
        },
      ),
    );
  }
}

/// TMDB 정보를 가져오지 못한 즐겨찾기 카드. 다른 카드는 그대로 두고 이 카드만 다시 조회한다.
class _MissingMovieCard extends StatelessWidget {
  const _MissingMovieCard({
    super.key,
    required this.item,
    required this.onRetry,
  });

  final FavoriteListItem item;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(
                  Icons.broken_image_outlined,
                  size: 40,
                  color: AppColors.label,
                ),
                const SizedBox(height: 8),
                Text(
                  item.errorMessage ?? '영화 정보가 없습니다.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: AppColors.body),
                ),
                const SizedBox(height: 12),
                MovieLogButton(
                  label: '정보 재조회',
                  height: 40,
                  isLoading: item.isRetrying,
                  onPressed: onRetry,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '영화 #${item.movieId}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ],
    );
  }
}

/// 당겨서 새로고침이 동작하도록 스크롤 가능한 안내 화면.
class _ScrollableMessage extends StatelessWidget {
  const _ScrollableMessage({
    required this.icon,
    required this.title,
    required this.body,
    this.iconColor = AppColors.label,
    this.action,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(icon, size: 48, color: iconColor),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      body,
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
            ),
          ),
        );
      },
    );
  }
}
