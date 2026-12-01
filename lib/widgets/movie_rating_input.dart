import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';

import '../theme/app_colors.dart';

class MovieRatingInput extends StatelessWidget {
  const MovieRatingInput({
    super.key,
    required this.rating,
    required this.onChanged,
    this.enabled = true,
  });

  final double rating;
  // RatingBar는 항상 double을 주므로 정수 모드에서도 1.0, 2.0 형태로 전달된다.
  final ValueChanged<double> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    // 좁은 화면에서도 별 5개가 한 줄에 보이도록 필요할 때만 줄인다.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: RatingBar.builder(
        initialRating: rating,
        // v6 서버 score는 1~5 정수라 반 점을 고를 수 없게 한다.
        minRating: 1,
        allowHalfRating: false,
        ignoreGestures: !enabled,
        itemCount: 5,
        itemSize: 40,
        unratedColor: AppColors.lavender,
        itemBuilder: (context, index) {
          return const Icon(Icons.star, color: AppColors.violet);
        },
        onRatingUpdate: onChanged,
      ),
    );
  }
}
