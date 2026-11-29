import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import 'movielog_button.dart';

/// 목록 아래의 더 보기 · 추가 로딩 · 다음 page 재시도 · 끝 안내.
///
/// [showLoadMoreButton]이 false면(무한 스크롤) 평소에는 버튼 없이 추가 로딩 인디케이터만 보이고,
/// 실패했을 때만 "다음 페이지 다시 시도" 버튼이 나타난다.
class MoviePageFooter extends StatelessWidget {
  const MoviePageFooter({
    super.key,
    required this.vm,
    this.showLoadMoreButton = true,
  });

  final PagedMoviesViewModel vm;
  final bool showLoadMoreButton;

  @override
  Widget build(BuildContext context) {
    if (!vm.hasMore && !vm.isLoadingMore && vm.loadMoreError == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          '더 이상 조회할 페이지가 없습니다.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppColors.label),
        ),
      );
    }

    final String? error = vm.loadMoreError;

    if (!showLoadMoreButton && error == null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: vm.isLoadingMore
              ? const CircularProgressIndicator(color: AppColors.primary)
              : const SizedBox(height: 36),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: <Widget>[
          if (error != null) ...<Widget>[
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.error),
            ),
            const SizedBox(height: 8),
          ],
          MovieLogButton(
            width: double.infinity,
            label: error == null ? '더 보기' : '다음 페이지 다시 시도',
            isLoading: vm.isLoadingMore,
            onPressed: vm.phase == LoadPhase.ready ? vm.loadNextPage : null,
          ),
        ],
      ),
    );
  }
}
