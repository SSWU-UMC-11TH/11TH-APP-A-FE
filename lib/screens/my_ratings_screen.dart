import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/models/rating_dto.dart';
import '../data/services/rating_api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/my_ratings_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/loading_overlay.dart';
import '../widgets/movie_list_loading.dart';
import '../widgets/movielog_button.dart';
import '../widgets/rating_card.dart';
import '../widgets/rating_dialog.dart';

// root Navigator 위에 열리는 자식 화면이라 하단 NavigationBar가 없다.
class MyRatingsScreen extends StatelessWidget {
  const MyRatingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<MyRatingsViewModel>(
      builder: (context, viewModel, child) {
        // 다중 삭제 중에는 뒤로 가기로 화면을 벗어날 수 없다.
        return PopScope(
          canPop: !viewModel.isDeletingSelected,
          child: Scaffold(
            appBar: CommonAppBar(
              title: '내가 등록한 평점',
              centerTitle: true,
              onBack: () => Navigator.maybePop(context),
            ),
            body: SafeArea(
              child: LoadingOverlay(
                isLoading: viewModel.isDeletingSelected,
                child: switch (viewModel.status) {
                  MyRatingsLoadStatus.idle ||
                  MyRatingsLoadStatus.loading => const MovieListLoading(),
                  MyRatingsLoadStatus.error => _MyRatingsError(
                    message: viewModel.refreshWarning ?? viewModel.message,
                    onRetry: () => context.read<MyRatingsViewModel>().load(),
                  ),
                  MyRatingsLoadStatus.empty => const _MyRatingsEmpty(),
                  MyRatingsLoadStatus.success => _MyRatingsList(
                    viewModel: viewModel,
                  ),
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<void> _onEditPressed(BuildContext context, RatingDto rating) async {
  final viewModel = context.read<MyRatingsViewModel>();
  await showDialog<bool>(
    context: context,
    // 저장 중 바깥 탭으로 닫히는 것도 막는다.
    barrierDismissible: false,
    builder: (_) => RatingDialog(
      initialScore: rating.score,
      // null이면 TextField가 빈 칸으로 시작한다.
      initialComment: rating.comment,
      onSubmit: (score, comment) => viewModel.updateRating(
        ratingId: rating.ratingId,
        score: score,
        comment: comment,
      ),
    ),
  );
}

Future<void> _onDeletePressed(BuildContext context, RatingDto rating) async {
  final viewModel = context.read<MyRatingsViewModel>();
  await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DeleteRatingDialog(
      title: '평점을 삭제할까요?',
      onConfirm: () => viewModel.deleteRating(rating.ratingId),
    ),
  );
}

Future<void> _onDeleteSelectedPressed(BuildContext context) async {
  final viewModel = context.read<MyRatingsViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final count = viewModel.selectedRatingIds.length;

  // 다중 삭제는 확인만 받고 Dialog를 바로 닫는다. 진행 표시는 화면 오버레이가 맡는다.
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => _DeleteRatingDialog(title: '선택한 평점 $count개를 삭제할까요?'),
  );
  if (confirmed != true || !context.mounted) return;

  final failed = await viewModel.deleteSelectedRatings();
  if (failed > 0) {
    messenger.showSnackBar(
      SnackBar(content: Text('$failed개 항목을 삭제하지 못했습니다. 선택된 항목을 다시 확인해 주세요.')),
    );
  }
}

class _MyRatingsList extends StatelessWidget {
  const _MyRatingsList({required this.viewModel});

  final MyRatingsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final notice = viewModel.message;
    final selectedCount = viewModel.selectedRatingIds.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  viewModel.isSelecting
                      ? '$selectedCount개 선택됨'
                      : '총 ${viewModel.ratings.length}개',
                  style: AppTextStyles.bodyMedium,
                ),
              ),
              TextButton(
                onPressed: viewModel.isSelecting
                    ? viewModel.cancelSelecting
                    : viewModel.startSelecting,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.violet,
                  textStyle: AppTextStyles.labelLarge,
                ),
                child: Text(viewModel.isSelecting ? '취소' : '편집'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              // 로그인이 아니라 회원가입으로 받은 학습용 memberId임을 밝힌다.
              Text(
                '학습용 회원(memberId ${viewModel.memberId})의 평점입니다.',
                style: AppTextStyles.labelMedium,
              ),
              if (notice != null) ...[
                const SizedBox(height: 4),
                Text(
                  notice,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              for (final entry in viewModel.ratings) ...[
                RatingCard(
                  entry: entry,
                  trailing: viewModel.isSelecting
                      ? Checkbox(
                          value: viewModel.selectedRatingIds.contains(
                            entry.rating.ratingId,
                          ),
                          activeColor: AppColors.violet,
                          onChanged: (_) =>
                              viewModel.toggleSelected(entry.rating.ratingId),
                        )
                      : _CardActions(
                          onEdit: () => _onEditPressed(context, entry.rating),
                          onDelete: () =>
                              _onDeletePressed(context, entry.rating),
                        ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
        if (viewModel.isSelecting)
          Padding(
            padding: const EdgeInsets.all(16),
            child: MovieLogButton(
              label: '선택한 $selectedCount개 삭제',
              width: double.infinity,
              onPressed: selectedCount > 0
                  ? () => _onDeleteSelectedPressed(context)
                  : null,
            ),
          ),
      ],
    );
  }
}

class _CardActions extends StatelessWidget {
  const _CardActions({required this.onEdit, required this.onDelete});

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined, color: AppColors.violet),
          tooltip: '수정',
        ),
        IconButton(
          onPressed: onDelete,
          icon: const Icon(Icons.delete_outline, color: AppColors.error),
          tooltip: '삭제',
        ),
      ],
    );
  }
}

// onConfirm이 있으면 삭제가 끝날 때까지 Dialog를 유지하고, 없으면 확인만 받고 닫는다.
class _DeleteRatingDialog extends StatefulWidget {
  const _DeleteRatingDialog({required this.title, this.onConfirm});

  final String title;
  final Future<void> Function()? onConfirm;

  @override
  State<_DeleteRatingDialog> createState() => _DeleteRatingDialogState();
}

class _DeleteRatingDialogState extends State<_DeleteRatingDialog> {
  bool _isDeleting = false;

  Future<void> _onConfirm() async {
    final onConfirm = widget.onConfirm;
    if (onConfirm == null) {
      Navigator.pop(context, true);
      return;
    }

    setState(() => _isDeleting = true);
    try {
      await onConfirm();
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is DioException
                ? writeErrorMessage(error)
                : '삭제하지 못했습니다. 잠시 후 다시 시도해 주세요.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isDeleting,
      child: AlertDialog(
        backgroundColor: AppColors.warmWhite,
        surfaceTintColor: Colors.transparent,
        title: Text(widget.title, style: AppTextStyles.titleSmall),
        content: const Text(
          '삭제한 평점은 복구할 수 없습니다.',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          MovieLogButton(
            label: '취소',
            onPressed: _isDeleting ? null : () => Navigator.pop(context, false),
          ),
          MovieLogButton(
            label: '삭제',
            isLoading: _isDeleting,
            onPressed: _onConfirm,
          ),
        ],
      ),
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
            const SizedBox(height: 4),
            const Text(
              '영화 상세에서 평점을 남겨보세요.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium,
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

// 회원가입 전이라 memberId가 없을 때 보여주는 안내 화면
class MyRatingsSignUpRequired extends StatelessWidget {
  const MyRatingsSignUpRequired({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: '내가 등록한 평점',
        centerTitle: true,
        onBack: () => context.pop(),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('학습용 회원가입이 필요합니다.', style: AppTextStyles.bodyLarge),
              const SizedBox(height: 16),
              MovieLogButton(
                label: '회원가입',
                width: 120,
                onPressed: () => context.push('/signup'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
