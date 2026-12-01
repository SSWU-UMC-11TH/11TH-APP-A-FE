import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

// 9주차부터 즐겨찾기는 제목 옆 FavoriteButton이 맡고, 하단에는 평점 버튼만 둔다.
class DetailActionBar extends StatelessWidget {
  const DetailActionBar({super.key, required this.onRateTap});

  // null이면 평점 버튼이 비활성화된다.
  final VoidCallback? onRateTap;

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
      ),
    );
  }
}
