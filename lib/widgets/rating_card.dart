import 'package:flutter/material.dart';

import '../data/models/rating_with_movie.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/movie_formatters.dart';
import 'tmdb_poster_image.dart';

class RatingCard extends StatelessWidget {
  const RatingCard({super.key, required this.entry, this.trailing});

  final RatingWithMovie entry;
  // 카드 오른쪽의 수정·삭제 버튼 또는 선택 CheckBox
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final rating = entry.rating;
    final movie = entry.movie;
    final comment = rating.comment;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            // 영화 정보를 못 찾으면 posterPath가 null이라 placeholder가 그려진다.
            child: TmdbPosterImage(
              posterPath: movie?.posterPath,
              width: 64,
              height: 96,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  movie?.title ?? '영화 정보를 찾을 수 없음',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyLarge.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                  ),
                ),
                // 제목이 없을 때도 어떤 영화의 평점인지 알 수 있게 movieId를 남긴다.
                if (movie == null)
                  Text(
                    'movieId ${rating.movieId}',
                    style: AppTextStyles.labelSmall,
                  ),
                const SizedBox(height: 4),
                _ScoreStars(score: rating.score),
                if (comment != null) ...[
                  const SizedBox(height: 6),
                  Text(comment, style: AppTextStyles.bodyMedium),
                ],
                const SizedBox(height: 6),
                Text(
                  formatDate(rating.createdAt),
                  style: AppTextStyles.labelSmall,
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _ScoreStars extends StatelessWidget {
  const _ScoreStars({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            i <= score ? Icons.star_rounded : Icons.star_outline_rounded,
            size: 18,
            color: AppColors.star,
          ),
        const SizedBox(width: 4),
        Text('$score', style: AppTextStyles.labelMedium),
      ],
    );
  }
}
