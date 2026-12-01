import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/movie_detail_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/detail_action_bar.dart';
import '../widgets/movie_info_section.dart';
import '../widgets/rating_dialog.dart';
import '../widgets/tmdb_poster_image.dart';

class MovieDetailScreen extends StatefulWidget {
  const MovieDetailScreen({super.key});

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  // 즐겨찾기는 아직 API 없이 화면 내부 상태로만 관리한다.
  bool _isFavorite = false;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  void _toggleFavorite() {
    setState(() => _isFavorite = !_isFavorite);
    _showMessage(_isFavorite ? '즐겨찾기에 추가했습니다.' : '즐겨찾기에서 삭제했습니다.');
  }

  Future<void> _rateMovie() async {
    final viewModel = context.read<MovieDetailViewModel>();
    final saved = await showDialog<bool>(
      context: context,
      // 저장 중 바깥 탭으로 닫히는 것도 막는다.
      barrierDismissible: false,
      builder: (_) => RatingDialog(
        onSubmit: (score, comment) async {
          // movieId는 ViewModel이 가진 TmdbMovieDto.id를 쓴다.
          await viewModel.createRating(score: score, comment: comment);
          if (viewModel.submitStatus != SubmitStatus.success) {
            throw StateError(viewModel.submitMessage ?? '저장에 실패했습니다.');
          }
        },
      ),
    );

    // 저장 요청과 Snackbar 사이에 화면이 사라졌을 수 있다.
    if (!mounted || saved != true) return;
    _showMessage('평점을 등록했습니다. 마이페이지의 "내가 등록한 평점"에서 확인할 수 있습니다.');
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
              child: MovieInfoSection(movie: movie),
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
      bottomNavigationBar: DetailActionBar(
        isFavorite: _isFavorite,
        onFavoriteTap: _toggleFavorite,
        // 회원가입 결과의 memberId가 없으면 등록 버튼을 끄고 회원가입으로 안내한다.
        onRateTap: viewModel.canRate ? _rateMovie : null,
        onSignUpTap: viewModel.canRate ? null : () => context.push('/signup'),
      ),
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
