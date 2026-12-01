import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class TermsCheckbox extends StatelessWidget {
  const TermsCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = '필수 약관에 동의합니다',
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  // 로그인 화면의 '이메일 저장'처럼 같은 모양의 다른 체크박스에도 재사용한다.
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 26,
          height: 26,
          // 기본 체크박스 상자(18)를 시안 크기(26)로 키움
          child: OverflowBox(
            maxWidth: 32,
            maxHeight: 32,
            child: Transform.scale(
              scale: 26 / 18,
              child: Checkbox(
                value: value,
                onChanged: (checked) => onChanged(checked ?? false),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                activeColor: AppColors.violet,
                checkColor: AppColors.white,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: AppTextStyles.bodyLarge),
      ],
    );
  }
}
