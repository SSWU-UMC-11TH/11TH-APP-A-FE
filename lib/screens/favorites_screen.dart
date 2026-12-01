import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models/favorite_list_item.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/movie_formatters.dart';
import '../view_models/favorites_view_model.dart';
import '../view_models/load_phase.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/movie_list_loading.dart';
import '../widgets/movielog_button.dart';
import '../widgets/tmdb_poster_image.dart';

// root Navigator 위에 열리는 자식 화면이라 하단 NavigationBar가 없다.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, required this.onOpenMovie});

  // 상세 화면에서 돌아올 때까지 기다린 뒤 목록을 다시 조회한다.
  final Future<void> Function(TmdbMovieDto movie) onOpenMovie;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoritesViewModel>().refresh();
    });
  }

  Future<void> _open(TmdbMovieDto movie) async {
    final viewModel = context.read<FavoritesViewModel>();
    await widget.onOpenMovie(movie);
    if (!mounted) return;
    // 상세에서 해제했다면 목록에서 사라지도록 다시 조회한다.
    await viewModel.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: '내 즐겨찾기',
        centerTitle: true,
        onBack: () => Navigator.maybePop(context),
      ),
      body: SafeArea(
        child: Consumer<FavoritesViewModel>(
          builder: (context, vm, _) {
            return switch (vm.phase) {
              LoadPhase.idle || LoadPhase.loading => const MovieListLoading(),
              LoadPhase.empty => const _FavoritesMessage(
                icon: Icons.bookmark_border,
                message: '아직 즐겨찾기한 영화가 없습니다.',
              ),
              LoadPhase.error => _FavoritesMessage(
                icon: Icons.error_outline,
                iconColor: AppColors.error,
                message: vm.errorMessage ?? '내 즐겨찾기 목록을 불러오지 못했습니다.',
                action: MovieLogButton(
                  label: '다시 시도',
                  width: 120,
                  onPressed: vm.refresh,
                ),
              ),
              LoadPhase.ready => RefreshIndicator(
                onRefresh: vm.refresh,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: vm.items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = vm.items[index];
                    return _FavoriteCard(
                      item: item,
                      onOpen: _open,
                      onRetry: () => vm.retryMovie(item.favorite.favoriteId),
                    );
                  },
                ),
              ),
            };
          },
        ),
      ),
    );
  }
}

class _FavoriteCard extends StatelessWidget {
  const _FavoriteCard({
    required this.item,
    required this.onOpen,
    required this.onRetry,
  });

  final FavoriteListItem item;
  final Future<void> Function(TmdbMovieDto movie) onOpen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final movie = item.movie;
    final year = releaseYear(movie?.releaseDate);

    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: movie == null ? null : () => onOpen(movie),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                // 영화 정보를 못 가져오면 posterPath가 null이라 placeholder가 그려진다.
                child: TmdbPosterImage(
                  posterPath: movie?.posterPath,
                  width: 64,
                  height: 96,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      movie?.title ?? '영화 #${item.favorite.movieId}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (movie == null)
                      Text(
                        item.errorMessage ?? '영화 정보가 없습니다.',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: AppColors.error,
                        ),
                      )
                    else if (year != null)
                      Text(year, style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 4),
                    Text(
                      '${formatDate(item.favorite.createdAt)} 즐겨찾기',
                      style: AppTextStyles.labelSmall,
                    ),
                  ],
                ),
              ),
              if (movie == null)
                // 이 카드만 다시 조회하고 다른 카드는 그대로 둔다.
                MovieLogButton(label: '정보 재조회', onPressed: onRetry)
              else
                const Icon(Icons.chevron_right, color: AppColors.gray),
            ],
          ),
        ),
      ),
    );
  }
}

class _FavoritesMessage extends StatelessWidget {
  const _FavoritesMessage({
    required this.icon,
    required this.message,
    this.iconColor = AppColors.gray,
    this.action,
  });

  final IconData icon;
  final Color iconColor;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: iconColor),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyLarge.copyWith(letterSpacing: 0),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
