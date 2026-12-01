import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class EditProfileButton extends StatelessWidget {
  const EditProfileButton({super.key, this.onPressed});

  // null이면 비활성. 내 정보를 불러온 뒤에만 프로필 수정으로 이동한다.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.violet,
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        tapTargetSize: MaterialTapTargetSize.padded,
        side: const BorderSide(color: AppColors.violet),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: AppTextStyles.bodyLarge.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      child: const Text('프로필 수정'),
    );
  }
}
