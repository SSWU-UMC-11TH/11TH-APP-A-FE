import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/my_ratings_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/movie_list_loading.dart';
import '../widgets/movielog_button.dart';
import '../widgets/rating_card.dart';

// root Navigator 위에 열리는 자식 화면이라 하단 NavigationBar가 없다.
class MyRatingsScreen extends StatelessWidget {
  const MyRatingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: '내가 등록한 평점',
        centerTitle: true,
        onBack: () => context.pop(),
      ),
      body: SafeArea(
        child: Consumer<MyRatingsViewModel>(
          builder: (context, viewModel, child) {
            return switch (viewModel.status) {
              MyRatingsLoadStatus.idle ||
              MyRatingsLoadStatus.loading => const MovieListLoading(),
              MyRatingsLoadStatus.error => _MyRatingsError(
                message: viewModel.message,
                onRetry: () => context.read<MyRatingsViewModel>().load(),
              ),
              MyRatingsLoadStatus.empty => const _MyRatingsEmpty(),
              MyRatingsLoadStatus.success => _MyRatingsList(
                viewModel: viewModel,
              ),
            };
          },
        ),
      ),
    );
  }
}

class _MyRatingsList extends StatelessWidget {
  const _MyRatingsList({required this.viewModel});

  final MyRatingsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final notice = viewModel.message;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 로그인한 본인의 평점으로 오해하지 않도록 조회 대상을 밝힌다.
        Text(
          '학습용 회원(memberId ${viewModel.memberId})의 공개 평점입니다.',
          style: AppTextStyles.labelMedium,
        ),
        if (notice != null) ...[
          const SizedBox(height: 4),
          Text(
            notice,
            style: AppTextStyles.labelMedium.copyWith(color: AppColors.error),
          ),
        ],
        const SizedBox(height: 12),
        for (final entry in viewModel.ratings) ...[
          RatingCard(entry: entry),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _MyRatingsEmpty extends StatelessWidget {
  const _MyRatingsEmpty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.star_border_rounded,
              size: 48,
              color: AppColors.gray,
            ),
            const SizedBox(height: 12),
            Text(
              '아직 등록한 평점이 없습니다.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyLarge.copyWith(letterSpacing: 0),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyRatingsError extends StatelessWidget {
  const _MyRatingsError({required this.onRetry, this.message});

  final VoidCallback onRetry;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: AppColors.error),
            const SizedBox(height: 12),
            Text(
              message ?? '평점을 불러오지 못했습니다.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyLarge.copyWith(letterSpacing: 0),
            ),
            const SizedBox(height: 16),
            // 화면 크기와 관계없이 같은 크기를 쓰는 고정 너비 예시
            MovieLogButton(label: '다시 시도', width: 120, onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
