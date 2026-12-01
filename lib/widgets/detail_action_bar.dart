import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class DetailActionBar extends StatelessWidget {
  const DetailActionBar({
    super.key,
    required this.isFavorite,
    required this.onFavoriteTap,
    required this.onRateTap,
    this.onSignUpTap,
  });

  final bool isFavorite;
  final VoidCallback onFavoriteTap;
  // null이면 평점 버튼이 비활성화된다.
  final VoidCallback? onRateTap;
  // 값이 있으면 평점 버튼 위에 학습용 회원가입 안내를 보여준다.
  final VoidCallback? onSignUpTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.warmWhite,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onSignUpTap != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '평점을 남기려면 학습용 회원가입이 필요합니다.',
                          style: AppTextStyles.bodyMedium,
                        ),
                      ),
                      TextButton(
                        onPressed: onSignUpTap,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.violet,
                          textStyle: AppTextStyles.labelLarge,
                        ),
                        child: const Text('회원가입'),
                      ),
                    ],
                  ),
                ),
              _buttons(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buttons() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onFavoriteTap,
            icon: Icon(
              isFavorite ? Icons.bookmark : Icons.bookmark_border,
              size: 20,
            ),
            label: const Text('즐겨찾기'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.violet,
              side: const BorderSide(color: AppColors.violet),
              minimumSize: const Size.fromHeight(48),
              shape: const StadiumBorder(),
              textStyle: AppTextStyles.labelLarge,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: onRateTap,
            icon: const Icon(Icons.rate_review_outlined, size: 20),
            label: const Text('평점 남기기'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.violet,
              foregroundColor: AppColors.white,
              disabledBackgroundColor: AppColors.lightViolet,
              disabledForegroundColor: AppColors.white,
              elevation: 0,
              minimumSize: const Size.fromHeight(48),
              shape: const StadiumBorder(),
              textStyle: AppTextStyles.labelLarge,
            ),
          ),
        ),
      ],
    );
  }
}
