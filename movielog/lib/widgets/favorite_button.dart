import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../view_models/favorite_detail_view_model.dart';

/// 영화 상세의 제목·정보 오른쪽에 두는 북마크(즐겨찾기) 버튼.
///
/// - 첫 여부 조회·등록·해제 중: 북마크 자리에만 인디케이터
/// - 서버 성공을 확인한 뒤에만 아이콘이 바뀌고, 결과는 Snackbar로 안내한다
/// - 첫 여부 조회에 실패하면 북마크를 누를 수 없고 아래에 새로고침 버튼이 보인다
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key});

  Future<void> _toggle(BuildContext context, FavoriteDetailViewModel vm) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    await vm.toggle();
    if (!context.mounted || vm.isDisposed) return;
    final String message =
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
      builder: (BuildContext context, FavoriteDetailViewModel vm, _) {
        final bool busy = vm.isLoading || vm.isSaving;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 62,
              height: 48,
              child: busy
                  ? const Center(
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          key: ValueKey<String>('favorite-progress'),
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  : IconButton(
                      tooltip: vm.isFavorite ? '즐겨찾기 해제' : '즐겨찾기 추가',
                      color: AppColors.primary,
                      iconSize: 28,
                      onPressed: vm.hasLoadedStatus
                          ? () => _toggle(context, vm)
                          : null,
                      icon: Icon(
                        vm.isFavorite ? Icons.bookmark : Icons.bookmark_border,
                      ),
                    ),
            ),
            const Text(
              '즐겨찾기',
              style: TextStyle(fontSize: 12, color: AppColors.body),
            ),
            // 첫 여부 조회에 실패했을 때만 같은 너비의 새로고침 버튼을 보여 준다.
            if (!vm.hasLoadedStatus && !vm.isLoading)
              SizedBox(
                width: 62,
                child: IconButton(
                  tooltip: '여부 다시 확인',
                  color: AppColors.primary,
                  onPressed: vm.load,
                  icon: const Icon(Icons.refresh),
                ),
              ),
          ],
        );
      },
    );
  }
}
