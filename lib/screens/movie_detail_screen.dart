import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/favorite_detail_view_model.dart';
import '../view_models/movie_detail_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/detail_action_bar.dart';
import '../widgets/favorite_button.dart';
import '../widgets/movie_info_section.dart';
import '../widgets/rating_dialog.dart';
import '../widgets/tmdb_poster_image.dart';

class MovieDetailScreen extends StatefulWidget {
  const MovieDetailScreen({super.key});

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  @override
  void initState() {
    super.initState();
    // build가 아니라 처음 만들어질 때 한 번만 서버의 즐겨찾기 여부를 조회한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoriteDetailViewModel>().load();
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _rateMovie() async {
    final viewModel = context.read<MovieDetailViewModel>();
    final favorite = context.read<FavoriteDetailViewModel>();
    final alreadyFavorite = favorite.isFavorite;
    // Dialog를 닫고 Snackbar로 보여줄 오류(이미 평점·이미 즐겨찾기·회원 없음)
    String? closedWithError;

    final saved = await showDialog<bool>(
      context: context,
      // 저장 중 바깥 탭으로 닫히는 것도 막는다.
      barrierDismissible: false,
      builder: (_) => RatingDialog(
        // 여부를 확인했고 아직 즐겨찾기하지 않은 영화일 때만 체크박스를 보여준다.
        showAddToFavorite: favorite.hasLoadedStatus && !alreadyFavorite,
        onSubmit: (score, comment, addToFavorites) async {
          // movieId는 ViewModel이 가진 TmdbMovieDto.id를 쓴다.
          await viewModel.saveRecord(
            score: score,
            comment: comment,
            alreadyFavorite: alreadyFavorite,
            addToFavorites: addToFavorites,
          );
          if (viewModel.submitStatus == SubmitStatus.success) return;
          if (viewModel.closeDialogOnError) {
            closedWithError = viewModel.submitMessage;
            return;
          }
          // 입력 오류·네트워크 실패는 Dialog를 열어 둔 채 이유를 보여준다.
          throw StateError(viewModel.submitMessage ?? '저장에 실패했습니다.');
        },
      ),
    );

    // 저장 요청과 Snackbar 사이에 화면이 사라졌을 수 있다.
    if (!mounted || saved != true) return;
    _showMessage(closedWithError ?? '평점을 저장했습니다.');
    // 통합 저장이나 오류 뒤에는 북마크를 서버 값으로 다시 맞춘다.
    favorite.load();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<MovieDetailViewModel>();
    final movie = viewModel.movie;

    return Scaffold(
      appBar: CommonAppBar(
        title: 'Cinema Archive',
        centerTitle: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/home'),
        actions: const [
          IconButton(
            onPressed: null,
            icon: Icon(Icons.share_outlined, color: AppColors.violet),
            tooltip: '공유',
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 2 / 3,
              child: TmdbPosterImage(posterPath: movie.posterPath),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: MovieInfoSection(movie: movie)),
                  const SizedBox(width: 8),
                  const FavoriteButton(),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '시놉시스',
                    style: AppTextStyles.titleSmall.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _Overview(overview: movie.overview),
                ],
              ),
            ),
          ],
        ),
      ),
      // 상세 화면은 로그인한 상태에서만 열리므로 바로 등록할 수 있다.
      bottomNavigationBar: DetailActionBar(onRateTap: _rateMovie),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.overview});

  final String overview;

  @override
  Widget build(BuildContext context) {
    // 줄거리가 없으면 화면 중앙에 안내 문구를 보여준다.
    if (overview.trim().isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text('줄거리 정보가 없어요.', style: AppTextStyles.bodyMedium),
        ),
      );
    }

    return Text(
      overview,
      style: AppTextStyles.bodyLarge.copyWith(
        color: AppColors.darkGray,
        letterSpacing: 0,
      ),
    );
  }
}
