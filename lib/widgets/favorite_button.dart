import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/favorite_detail_view_model.dart';

// 영화 상세 제목·정보 오른쪽의 북마크 버튼. 결과는 서버 응답에 따라 Snackbar로 안내한다.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key});

  Future<void> _toggle(BuildContext context, FavoriteDetailViewModel vm) async {
    final messenger = ScaffoldMessenger.of(context);
    await vm.toggle();
    if (!context.mounted) return;
    final message =
        vm.errorMessage ?? (vm.isFavorite ? '즐겨찾기에 추가했습니다.' : '즐겨찾기에서 삭제했습니다.');
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FavoriteDetailViewModel>(
      builder: (context, vm, _) {
        final busy = vm.isLoading || vm.isSaving;
        // 첫 여부 조회에 실패했을 때만 다시 확인 버튼을 보여준다.
        final showRetry = !vm.hasLoadedStatus && !vm.isLoading;
        return SizedBox(
          width: 62,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 48,
                child: busy
                    // 요청 중에는 북마크 자리에만 인디케이터를 보여준다.
                    ? const Center(
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.violet,
                          ),
                        ),
                      )
                    : IconButton(
                        color: AppColors.violet,
                        tooltip: showRetry ? '여부 다시 확인' : '즐겨찾기',
                        onPressed: showRetry
                            ? vm.load
                            : () => _toggle(context, vm),
                        icon: Icon(
                          showRetry
                              ? Icons.refresh
                              : vm.isFavorite
                              ? Icons.bookmark
                              : Icons.bookmark_border,
                        ),
                      ),
              ),
              const Text('즐겨찾기', style: AppTextStyles.labelMedium),
            ],
          ),
        );
      },
    );
  }
}
